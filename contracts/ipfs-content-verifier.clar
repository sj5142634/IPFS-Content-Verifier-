(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_ALREADY_VERIFIED (err u101))
(define-constant ERR_NOT_FOUND (err u102))
(define-constant ERR_INVALID_HASH (err u103))
(define-constant ERR_INVALID_CONTENT_TYPE (err u104))
(define-constant ERR_INSUFFICIENT_STAKE (err u105))
(define-constant ERR_ALREADY_CHALLENGED (err u106))
(define-constant ERR_CHALLENGE_EXPIRED (err u107))
(define-constant ERR_INVALID_CHALLENGE (err u108))
(define-constant ERR_ALREADY_SUBSCRIBED (err u109))
(define-constant ERR_NOT_SUBSCRIBED (err u110))
(define-constant ERR_SUBSCRIPTION_LIMIT_REACHED (err u111))
(define-constant ERR_SELF_SUBSCRIPTION (err u112))
(define-constant ERR_CONTENT_EXPIRED (err u113))
(define-constant ERR_RENEWAL_TOO_EARLY (err u114))
(define-constant ERR_INSUFFICIENT_RENEWAL_FEE (err u115))
(define-constant ERR_GRACE_PERIOD_EXPIRED (err u116))
(define-constant ERR_ALREADY_ENDORSED (err u117))
(define-constant ERR_NOT_ENDORSED (err u118))
(define-constant ERR_SELF_ENDORSEMENT (err u119))
(define-constant ERR_ENDORSEMENT_LIMIT_REACHED (err u120))

(define-constant ERR_SELF_RATING (err u121))
(define-constant ERR_INVALID_RATING (err u122))
(define-constant ERR_ALIAS_EXISTS (err u130))
(define-constant ERR_ALIAS_UNAUTHORIZED (err u131))

(define-constant MIN_STAKE u1000000)
(define-constant MIN_ENDORSEMENT_STAKE u500000)
(define-constant MAX_ENDORSEMENTS_PER_CONTENT u20)
(define-constant CONTENT_DURATION u1008)
(define-constant RENEWAL_FEE_PERCENTAGE u20)
(define-constant GRACE_PERIOD u144)
(define-constant MAX_SUBSCRIPTIONS u50)
(define-constant CHALLENGE_PERIOD u144)
(define-constant REWARD_PERCENTAGE u10)

(define-constant MIN_RATING u1)
(define-constant MAX_RATING u5)
(define-constant MAX_RATERS_PER_CONTENT u100)
(define-constant MAX_USER_RATED_CONTENT u100)
(define-constant MAX_ALIAS_HISTORY u50)

(define-data-var next-content-id uint u1)
(define-data-var total-verified-content uint u0)
(define-data-var contract-balance uint u0)

(define-map content-registry
  uint
  {
    ipfs-hash: (string-ascii 46),
    content-type: (string-ascii 50),
    size: uint,
    verifier: principal,
    verification-time: uint,
    stake-amount: uint,
    challenge-count: uint,
    is-active: bool,
    expiration-height: uint,
    renewal-count: uint,
    last-renewal-height: uint
  }
)

(define-map content-challenges
  uint
  {
    challenger: principal,
    challenge-time: uint,
    stake-amount: uint,
    reason: (string-ascii 100),
    is-resolved: bool,
    resolution: (optional bool)
  }
)

(define-map verifier-stats
  principal
  {
    total-verified: uint,
    total-stake: uint,
    reputation-score: uint,
    successful-challenges: uint,
    failed-challenges: uint
  }
)

(define-map content-hash-lookup
  (string-ascii 46)
  uint
)

(define-map user-content-list
  principal
  (list 100 uint)
)

(define-map user-subscriptions
  principal
  (list 50 principal)
)

(define-map verifier-subscribers
  principal
  (list 100 principal)
)

(define-map subscription-stats
  principal
  {
    subscription-count: uint,
    subscriber-count: uint,
    total-content-from-subscriptions: uint
  }
)

(define-map content-endorsements
  uint
  {
    endorsers: (list 20 principal),
    total-endorsement-stake: uint,
    endorsement-count: uint,
    trust-score: uint
  }
)

(define-map endorser-details
  {content-id: uint, endorser: principal}
  {
    stake-amount: uint,
    endorsement-time: uint,
    is-active: bool
  }
)

(define-map user-endorsements
  principal
  (list 50 uint)
)

(define-map content-ratings
  uint
  {
    average-rating: uint,
    rating-count: uint,
    raters: (list 100 principal)
  }
)

(define-map user-rating-details
  {content-id: uint, rater: principal}
  {
    rating: uint
  }
)

(define-map user-rated-content
  principal
  (list 100 uint)
)

(define-map content-alias-registry
  (string-ascii 30)
  {
    owner: principal,
    current-content-id: uint,
    history: (list 50 uint)
  }
)

(define-map alias-owner-index
  principal
  (list 50 (string-ascii 30))
)

(define-read-only (get-content-info (content-id uint))
  (map-get? content-registry content-id)
)

(define-read-only (get-content-by-hash (ipfs-hash (string-ascii 46)))
  (match (map-get? content-hash-lookup ipfs-hash)
    content-id (get-content-info content-id)
    none
  )
)

(define-read-only (get-verifier-stats (verifier principal))
  (map-get? verifier-stats verifier)
)

(define-read-only (get-content-challenge (content-id uint))
  (map-get? content-challenges content-id)
)

(define-read-only (get-user-content (user principal))
  (default-to (list) (map-get? user-content-list user))
)

(define-read-only (get-user-subscriptions (user principal))
  (default-to (list) (map-get? user-subscriptions user))
)

(define-read-only (get-verifier-subscribers (verifier principal))
  (default-to (list) (map-get? verifier-subscribers verifier))
)

(define-read-only (get-subscription-stats (user principal))
  (map-get? subscription-stats user)
)

(define-read-only (is-subscribed-to (subscriber principal) (verifier principal))
  (is-some (index-of? (get-user-subscriptions subscriber) verifier))
)

(define-read-only (is-content-expired (content-id uint))
  (match (get-content-info content-id)
    content-data (> stacks-block-height (get expiration-height content-data))
    true
  )
)

(define-read-only (is-in-grace-period (content-id uint))
  (match (get-content-info content-id)
    content-data 
      (let
        (
          (expiration (get expiration-height content-data))
          (grace-end (+ expiration GRACE_PERIOD))
        )
        (and 
          (> stacks-block-height expiration)
          (<= stacks-block-height grace-end)
        )
      )
    false
  )
)

(define-read-only (get-renewal-fee (content-id uint))
  (match (get-content-info content-id)
    content-data 
      (/ (* (get stake-amount content-data) RENEWAL_FEE_PERCENTAGE) u100)
    u0
  )
)

(define-read-only (blocks-until-expiration (content-id uint))
  (match (get-content-info content-id)
    content-data
      (if (> stacks-block-height (get expiration-height content-data))
        u0
        (- (get expiration-height content-data) stacks-block-height)
      )
    u0
  )
)

(define-read-only (get-content-endorsements (content-id uint))
  (map-get? content-endorsements content-id)
)

(define-read-only (get-endorser-details (content-id uint) (endorser principal))
  (map-get? endorser-details {content-id: content-id, endorser: endorser})
)

(define-read-only (get-user-endorsements (user principal))
  (default-to (list) (map-get? user-endorsements user))
)

(define-read-only (get-content-rating (content-id uint))
  (map-get? content-ratings content-id)
)

(define-read-only (get-user-rating (content-id uint) (rater principal))
  (map-get? user-rating-details {content-id: content-id, rater: rater})
)

(define-read-only (get-user-rated-content (user principal))
  (default-to (list) (map-get? user-rated-content user))
)

(define-read-only (has-endorsed (content-id uint) (endorser principal))
  (match (get-endorser-details content-id endorser)
    details (get is-active details)
    false
  )
)

(define-read-only (calculate-trust-score (endorsement-count uint) (total-stake uint))
  (let
    (
      (base-score (* endorsement-count u10))
      (stake-bonus (/ total-stake u1000000))
    )
    (+ base-score stake-bonus)
  )
)

(define-private (calculate-updated-average (old-average uint) (old-count uint) (old-rating uint) (new-rating uint) (is-update bool))
  (let
    (
      (sum (+ (* old-average old-count) new-rating))
      (adjusted-sum (if is-update (- sum old-rating) sum))
      (adjusted-count (if is-update old-count (+ old-count u1)))
    )
    (if (is-eq adjusted-count u0) u0 (/ adjusted-sum adjusted-count))
  )
)

(define-read-only (get-next-content-id)
  (var-get next-content-id)
)

(define-read-only (get-total-verified-content)
  (var-get total-verified-content)
)

(define-read-only (get-contract-balance)
  (var-get contract-balance)
)

(define-read-only (is-hash-valid (ipfs-hash (string-ascii 46)))
  (and
    (>= (len ipfs-hash) u46)
    (<= (len ipfs-hash) u46)
    (is-eq (unwrap-panic (slice? ipfs-hash u0 u2)) "Qm")
  )
)

(define-read-only (calculate-reputation-score (successful uint) (failed uint) (total uint))
  (if (is-eq total u0)
    u100
    (+ u50 (/ (* successful u50) total))
  )
)

(define-private (update-verifier-stats (verifier principal) (stake-amount uint))
  (let
    (
      (current-stats (default-to 
        {total-verified: u0, total-stake: u0, reputation-score: u100, successful-challenges: u0, failed-challenges: u0}
        (map-get? verifier-stats verifier)
      ))
      (new-total (+ (get total-verified current-stats) u1))
      (new-stake (+ (get total-stake current-stats) stake-amount))
      (new-reputation (calculate-reputation-score 
        (get successful-challenges current-stats) 
        (get failed-challenges current-stats) 
        new-total
      ))
    )
    (map-set verifier-stats verifier 
      (merge current-stats {
        total-verified: new-total,
        total-stake: new-stake,
        reputation-score: new-reputation
      })
    )
  )
)

(define-private (add-content-to-user-list (user principal) (content-id uint))
  (let
    (
      (current-list (default-to (list) (map-get? user-content-list user)))
    )
    (map-set user-content-list user (unwrap-panic (as-max-len? (append current-list content-id) u100)))
  )
)

(define-private (update-subscription-stats (user principal) (is-subscribing bool))
  (let
    (
      (current-stats (default-to 
        {subscription-count: u0, subscriber-count: u0, total-content-from-subscriptions: u0}
        (map-get? subscription-stats user)
      ))
      (new-subscription-count (if is-subscribing
        (+ (get subscription-count current-stats) u1)
        (- (get subscription-count current-stats) u1)
      ))
    )
    (map-set subscription-stats user 
      (merge current-stats {subscription-count: new-subscription-count})
    )
  )
)

(define-private (update-subscriber-stats (verifier principal) (is-new-subscriber bool))
  (let
    (
      (current-stats (default-to 
        {subscription-count: u0, subscriber-count: u0, total-content-from-subscriptions: u0}
        (map-get? subscription-stats verifier)
      ))
      (new-subscriber-count (if is-new-subscriber
        (+ (get subscriber-count current-stats) u1)
        (- (get subscriber-count current-stats) u1)
      ))
    )
    (map-set subscription-stats verifier 
      (merge current-stats {subscriber-count: new-subscriber-count})
    )
  )
)

(define-public (verify-content 
  (ipfs-hash (string-ascii 46))
  (content-type (string-ascii 50))
  (size uint)
  (stake-amount uint)
)
  (let
    (
      (content-id (var-get next-content-id))
      (verification-time stacks-block-height)
    )
    (asserts! (is-hash-valid ipfs-hash) ERR_INVALID_HASH)
    (asserts! (>= stake-amount MIN_STAKE) ERR_INSUFFICIENT_STAKE)
    (asserts! (> (len content-type) u0) ERR_INVALID_CONTENT_TYPE)
    (asserts! (is-none (map-get? content-hash-lookup ipfs-hash)) ERR_ALREADY_VERIFIED)
    
    (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))
    
    (map-set content-registry content-id {
      ipfs-hash: ipfs-hash,
      content-type: content-type,
      size: size,
      verifier: tx-sender,
      verification-time: verification-time,
      stake-amount: stake-amount,
      challenge-count: u0,
      is-active: true,
      expiration-height: (+ verification-time CONTENT_DURATION),
      renewal-count: u0,
      last-renewal-height: u0
    })
    
    (map-set content-hash-lookup ipfs-hash content-id)
    (update-verifier-stats tx-sender stake-amount)
    (add-content-to-user-list tx-sender content-id)
    
    (var-set next-content-id (+ content-id u1))
    (var-set total-verified-content (+ (var-get total-verified-content) u1))
    (var-set contract-balance (+ (var-get contract-balance) stake-amount))
    
    (ok content-id)
  )
)

(define-public (challenge-content (content-id uint) (reason (string-ascii 100)) (stake-amount uint))
  (let
    (
      (content-info (unwrap! (map-get? content-registry content-id) ERR_NOT_FOUND))
      (challenge-time stacks-block-height)
    )
    (asserts! (get is-active content-info) ERR_NOT_FOUND)
    (asserts! (>= stake-amount MIN_STAKE) ERR_INSUFFICIENT_STAKE)
    (asserts! (is-none (map-get? content-challenges content-id)) ERR_ALREADY_CHALLENGED)
    (asserts! (not (is-eq tx-sender (get verifier content-info))) ERR_UNAUTHORIZED)
    
    (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))
    
    (map-set content-challenges content-id {
      challenger: tx-sender,
      challenge-time: challenge-time,
      stake-amount: stake-amount,
      reason: reason,
      is-resolved: false,
      resolution: none
    })
    
    (map-set content-registry content-id 
      (merge content-info {challenge-count: (+ (get challenge-count content-info) u1)})
    )
    
    (var-set contract-balance (+ (var-get contract-balance) stake-amount))
    
    (ok true)
  )
)

(define-public (resolve-challenge (content-id uint) (is-valid bool))
  (let
    (
      (content-info (unwrap! (map-get? content-registry content-id) ERR_NOT_FOUND))
      (challenge-info (unwrap! (map-get? content-challenges content-id) ERR_INVALID_CHALLENGE))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (not (get is-resolved challenge-info)) ERR_INVALID_CHALLENGE)
    (asserts! (< (- stacks-block-height (get challenge-time challenge-info)) CHALLENGE_PERIOD) ERR_CHALLENGE_EXPIRED)
    
    (let
      (
        (verifier (get verifier content-info))
        (challenger (get challenger challenge-info))
        (verifier-stake (get stake-amount content-info))
        (challenger-stake (get stake-amount challenge-info))
        (reward-amount (/ (* (+ verifier-stake challenger-stake) REWARD_PERCENTAGE) u100))
      )
      (if is-valid
        (begin
          (try! (as-contract (stx-transfer? (+ challenger-stake reward-amount) tx-sender verifier)))
          (update-verifier-reputation verifier true)
          (update-verifier-reputation challenger false)
        )
        (begin
          (try! (as-contract (stx-transfer? (+ verifier-stake reward-amount) tx-sender challenger)))
          (map-set content-registry content-id (merge content-info {is-active: false}))
          (update-verifier-reputation verifier false)
          (update-verifier-reputation challenger true)
        )
      )
      
      (map-set content-challenges content-id
        (merge challenge-info {is-resolved: true, resolution: (some is-valid)})
      )
      
      (var-set contract-balance (- (var-get contract-balance) (+ verifier-stake challenger-stake)))
      
      (ok is-valid)
    )
  )
)

(define-private (update-verifier-reputation (verifier principal) (success bool))
  (let
    (
      (current-stats (default-to 
        {total-verified: u0, total-stake: u0, reputation-score: u100, successful-challenges: u0, failed-challenges: u0}
        (map-get? verifier-stats verifier)
      ))
      (new-successful (if success (+ (get successful-challenges current-stats) u1) (get successful-challenges current-stats)))
      (new-failed (if success (get failed-challenges current-stats) (+ (get failed-challenges current-stats) u1)))
      (total-challenges (+ new-successful new-failed))
      (new-reputation (calculate-reputation-score new-successful new-failed total-challenges))
    )
    (map-set verifier-stats verifier 
      (merge current-stats {
        successful-challenges: new-successful,
        failed-challenges: new-failed,
        reputation-score: new-reputation
      })
    )
  )
)

(define-public (withdraw-stake (content-id uint))
  (let
    (
      (content-info (unwrap! (map-get? content-registry content-id) ERR_NOT_FOUND))
      (challenge-info (map-get? content-challenges content-id))
    )
    (asserts! (is-eq tx-sender (get verifier content-info)) ERR_UNAUTHORIZED)
    (asserts! (get is-active content-info) ERR_NOT_FOUND)
    
    (match challenge-info
      challenge-data
        (asserts! (and 
          (get is-resolved challenge-data)
          (is-eq (unwrap-panic (get resolution challenge-data)) true)
        ) ERR_INVALID_CHALLENGE)
      true
    )
    
    (let
      (
        (stake-amount (get stake-amount content-info))
      )
      (try! (as-contract (stx-transfer? stake-amount tx-sender (get verifier content-info))))
      (map-set content-registry content-id (merge content-info {is-active: false}))
      (var-set contract-balance (- (var-get contract-balance) stake-amount))
      (ok stake-amount)
    )
  )
)

(define-public (subscribe-to-verifier (verifier principal))
  (let
    (
      (current-subscriptions (get-user-subscriptions tx-sender))
      (current-subscribers (get-verifier-subscribers verifier))
      (subscription-count (len current-subscriptions))
    )
    (asserts! (not (is-eq tx-sender verifier)) ERR_SELF_SUBSCRIPTION)
    (asserts! (< subscription-count MAX_SUBSCRIPTIONS) ERR_SUBSCRIPTION_LIMIT_REACHED)
    (asserts! (not (is-subscribed-to tx-sender verifier)) ERR_ALREADY_SUBSCRIBED)
    
    (map-set user-subscriptions tx-sender 
      (unwrap-panic (as-max-len? (append current-subscriptions verifier) u50))
    )
    (map-set verifier-subscribers verifier 
      (unwrap-panic (as-max-len? (append current-subscribers tx-sender) u100))
    )
    
    (update-subscription-stats tx-sender true)
    (update-subscriber-stats verifier true)
    
    (ok true)
  )
)

(define-public (unsubscribe-from-verifier (verifier principal))
  (let
    (
      (current-subscriptions (get-user-subscriptions tx-sender))
      (current-subscribers (get-verifier-subscribers verifier))
      (subscription-index (index-of? current-subscriptions verifier))
      (subscriber-index (index-of? current-subscribers tx-sender))
    )
    (asserts! (is-subscribed-to tx-sender verifier) ERR_NOT_SUBSCRIBED)
    
    (match subscription-index
      idx (map-set user-subscriptions tx-sender 
        (unwrap-panic (as-max-len? (concat 
          (unwrap-panic (slice? current-subscriptions u0 idx))
          (unwrap-panic (slice? current-subscriptions (+ idx u1) (len current-subscriptions)))
        ) u50))
      )
      false
    )
    
    (match subscriber-index
      idx (map-set verifier-subscribers verifier 
        (unwrap-panic (as-max-len? (concat 
          (unwrap-panic (slice? current-subscribers u0 idx))
          (unwrap-panic (slice? current-subscribers (+ idx u1) (len current-subscribers)))
        ) u100))
      )
      false
    )
    
    (update-subscription-stats tx-sender false)
    (update-subscriber-stats verifier false)
    
    (ok true)
  )
)

(define-read-only (get-content-from-subscriptions (user principal) (limit uint))
  (let
    (
      (subscriptions (get-user-subscriptions user))
      (content-ids (fold collect-content-from-verifiers subscriptions (list)))
    )
    (if (<= (len content-ids) limit)
      content-ids
      (unwrap-panic (slice? content-ids u0 limit))
    )
  )
)

(define-private (collect-content-from-verifiers (verifier principal) (accumulated-content (list 500 uint)))
  (let
    (
      (verifier-content (get-user-content verifier))
      (combined-content (concat accumulated-content verifier-content))
    )
    (unwrap-panic (as-max-len? combined-content u500))
  )
)

(define-read-only (get-trusted-content-by-type (user principal) (content-type-filter (string-ascii 50)))
  (get-content-from-subscriptions user u100)
)

(define-read-only (get-subscription-feed (user principal) (offset uint) (limit uint))
  (let
    (
      (all-subscription-content (get-content-from-subscriptions user u500))
      (total-content (len all-subscription-content))
      (end-index (+ offset limit))
      (adjusted-end (if (> end-index total-content) total-content end-index))
    )
    (if (>= offset total-content)
      (list)
      (unwrap-panic (slice? all-subscription-content offset adjusted-end))
    )
  )
)

(define-public (renew-content (content-id uint))
  (let
    (
      (content-info (unwrap! (get-content-info content-id) ERR_NOT_FOUND))
      (renewal-fee (get-renewal-fee content-id))
      (current-height stacks-block-height)
    )
    (asserts! (is-eq tx-sender (get verifier content-info)) ERR_UNAUTHORIZED)
    (asserts! (get is-active content-info) ERR_NOT_FOUND)
    (asserts! (or 
      (is-content-expired content-id) 
      (is-in-grace-period content-id)
      (< (blocks-until-expiration content-id) u144)
    ) ERR_RENEWAL_TOO_EARLY)
    (asserts! (>= renewal-fee MIN_STAKE) ERR_INSUFFICIENT_RENEWAL_FEE)
    
    (if (> current-height (+ (get expiration-height content-info) GRACE_PERIOD))
      (asserts! false ERR_GRACE_PERIOD_EXPIRED)
      true
    )
    
    (try! (stx-transfer? renewal-fee tx-sender (as-contract tx-sender)))
    
    (let
      (
        (new-expiration (+ current-height CONTENT_DURATION))
        (new-renewal-count (+ (get renewal-count content-info) u1))
      )
      (map-set content-registry content-id 
        (merge content-info {
          expiration-height: new-expiration,
          renewal-count: new-renewal-count,
          last-renewal-height: current-height,
          is-active: true
        })
      )
      
      (var-set contract-balance (+ (var-get contract-balance) renewal-fee))
      
      (ok new-expiration)
    )
  )
)

(define-public (batch-renew-content (content-ids (list 10 uint)))
  (let
    (
      (results (map renew-single-content content-ids))
      (successful-renewals (len (filter is-renewal-success results)))
    )
    (ok successful-renewals)
  )
)

(define-private (renew-single-content (content-id uint))
  (match (renew-content content-id)
    success-value {success: true, content-id: content-id}
    error-value {success: false, content-id: content-id}
  )
)

(define-private (is-renewal-success (result {success: bool, content-id: uint}))
  (get success result)
)

(define-public (expire-content (content-id uint))
  (let
    (
      (content-info (unwrap! (get-content-info content-id) ERR_NOT_FOUND))
      (current-height stacks-block-height)
      (grace-deadline (+ (get expiration-height content-info) GRACE_PERIOD))
    )
    (asserts! (> current-height grace-deadline) ERR_GRACE_PERIOD_EXPIRED)
    
    (map-set content-registry content-id 
      (merge content-info {is-active: false})
    )
    
    (ok true)
  )
)

(define-read-only (get-expired-content (limit uint))
  (let
    (
      (current-height stacks-block-height)
      (all-content-ids (generate-content-id-list (var-get next-content-id)))
      (expired-content (fold check-content-expiration all-content-ids (list)))
    )
    (if (<= (len expired-content) limit)
      expired-content
      (unwrap-panic (slice? expired-content u0 limit))
    )
  )
)

(define-private (generate-content-id-list (max-id uint))
  (let
    (
      (id-list (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10))
    )
    (if (> max-id u10)
      (concat id-list (list u11 u12 u13 u14 u15 u16 u17 u18 u19 u20))
      id-list
    )
  )
)

(define-private (check-content-expiration (content-id uint) (acc (list 100 uint)))
  (if (and 
    (< content-id (var-get next-content-id))
    (is-content-expired content-id)
    (not (is-in-grace-period content-id))
  )
    (unwrap-panic (as-max-len? (append acc content-id) u100))
    acc
  )
)

(define-public (endorse-content (content-id uint) (stake-amount uint))
  (let
    (
      (content-info (unwrap! (get-content-info content-id) ERR_NOT_FOUND))
      (current-endorsements (default-to 
        {endorsers: (list), total-endorsement-stake: u0, endorsement-count: u0, trust-score: u0}
        (get-content-endorsements content-id)
      ))
      (current-endorsers (get endorsers current-endorsements))
      (endorsement-time stacks-block-height)
    )
    (asserts! (get is-active content-info) ERR_NOT_FOUND)
    (asserts! (not (is-content-expired content-id)) ERR_CONTENT_EXPIRED)
    (asserts! (not (is-eq tx-sender (get verifier content-info))) ERR_SELF_ENDORSEMENT)
    (asserts! (not (has-endorsed content-id tx-sender)) ERR_ALREADY_ENDORSED)
    (asserts! (>= stake-amount MIN_ENDORSEMENT_STAKE) ERR_INSUFFICIENT_STAKE)
    (asserts! (< (get endorsement-count current-endorsements) MAX_ENDORSEMENTS_PER_CONTENT) ERR_ENDORSEMENT_LIMIT_REACHED)
    
    (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))
    
    (let
      (
        (new-endorsers (unwrap-panic (as-max-len? (append current-endorsers tx-sender) u20)))
        (new-total-stake (+ (get total-endorsement-stake current-endorsements) stake-amount))
        (new-count (+ (get endorsement-count current-endorsements) u1))
        (new-trust-score (calculate-trust-score new-count new-total-stake))
      )
      (map-set content-endorsements content-id {
        endorsers: new-endorsers,
        total-endorsement-stake: new-total-stake,
        endorsement-count: new-count,
        trust-score: new-trust-score
      })
      
      (map-set endorser-details {content-id: content-id, endorser: tx-sender} {
        stake-amount: stake-amount,
        endorsement-time: endorsement-time,
        is-active: true
      })
      
      (let
        (
          (user-endorsement-list (get-user-endorsements tx-sender))
        )
        (map-set user-endorsements tx-sender 
          (unwrap-panic (as-max-len? (append user-endorsement-list content-id) u50))
        )
      )
      
      (var-set contract-balance (+ (var-get contract-balance) stake-amount))
      
      (ok new-trust-score)
    )
  )
)

(define-public (withdraw-endorsement (content-id uint))
  (let
    (
      (content-info (unwrap! (get-content-info content-id) ERR_NOT_FOUND))
      (endorsement-info (unwrap! (get-endorser-details content-id tx-sender) ERR_NOT_ENDORSED))
      (current-endorsements (unwrap! (get-content-endorsements content-id) ERR_NOT_FOUND))
    )
    (asserts! (get is-active endorsement-info) ERR_NOT_ENDORSED)
    
    (let
    (
    (stake-amount (get stake-amount endorsement-info))
    (current-endorsers (get endorsers current-endorsements))
    (endorser-index (index-of? current-endorsers tx-sender))
    (new-total-stake (- (get total-endorsement-stake current-endorsements) stake-amount))
    (new-count (- (get endorsement-count current-endorsements) u1))
    (new-trust-score (calculate-trust-score new-count new-total-stake))
    (new-endorsers (match endorser-index
      idx (unwrap-panic (as-max-len? (concat
        (unwrap-panic (slice? current-endorsers u0 idx))
          (unwrap-panic (slice? current-endorsers (+ idx u1) (len current-endorsers)))
            ) u20))
            current-endorsers
          ))
        )
      (map-set content-endorsements content-id {
        endorsers: new-endorsers,
        total-endorsement-stake: new-total-stake,
        endorsement-count: new-count,
        trust-score: new-trust-score
      })
      
      (map-set endorser-details {content-id: content-id, endorser: tx-sender} 
        (merge endorsement-info {is-active: false})
      )
      
      (try! (as-contract (stx-transfer? stake-amount tx-sender tx-sender)))
      (var-set contract-balance (- (var-get contract-balance) stake-amount))
      
      (ok stake-amount)
    )
  )
)

(define-public (rate-content (content-id uint) (rating uint))
  (let
    (
      (content-info (unwrap! (get-content-info content-id) ERR_NOT_FOUND))
      (rating-data (default-to {average-rating: u0, rating-count: u0, raters: (list)} (map-get? content-ratings content-id)))
      (existing-rating (map-get? user-rating-details {content-id: content-id, rater: tx-sender}))
      (current-average (get average-rating rating-data))
      (current-count (get rating-count rating-data))
      (current-raters (get raters rating-data))
      (is-self (is-eq tx-sender (get verifier content-info)))
      (is-valid-rating (and (>= rating MIN_RATING) (<= rating MAX_RATING)))
    )
    (asserts! (get is-active content-info) ERR_NOT_FOUND)
    (asserts! (not (is-content-expired content-id)) ERR_CONTENT_EXPIRED)
    (asserts! (not is-self) ERR_SELF_RATING)
    (asserts! is-valid-rating ERR_INVALID_RATING)
    (match existing-rating
      prev
        (let
          (
            (old-rating (get rating prev))
            (new-average (calculate-updated-average current-average current-count old-rating rating true))
          )
          (map-set content-ratings content-id {
            average-rating: new-average,
            rating-count: current-count,
            raters: current-raters
          })
          (map-set user-rating-details {content-id: content-id, rater: tx-sender} {rating: rating})
          (ok new-average)
        )
      (let
        (
          (new-average (calculate-updated-average current-average current-count u0 rating false))
          (new-count (+ current-count u1))
          (new-raters (unwrap-panic (as-max-len? (append current-raters tx-sender) u100)))
          (user-list (get-user-rated-content tx-sender))
          (new-user-list (unwrap-panic (as-max-len? (append user-list content-id) u100)))
        )
        (asserts! (< (len current-raters) MAX_RATERS_PER_CONTENT) ERR_ENDORSEMENT_LIMIT_REACHED)
        (map-set content-ratings content-id {
          average-rating: new-average,
          rating-count: new-count,
          raters: new-raters
        })
        (map-set user-rating-details {content-id: content-id, rater: tx-sender} {rating: rating})
        (map-set user-rated-content tx-sender new-user-list)
        (ok new-average)
      )
    )
  )
)

(define-read-only (get-rated-content (limit uint))
  (let
    (
      (all-content-ids (generate-content-id-list (var-get next-content-id)))
      (rated (fold collect-rated-content all-content-ids (list)))
    )
    (if (<= (len rated) limit)
      rated
      (unwrap-panic (slice? rated u0 limit))
    )
  )
)

(define-private (collect-rated-content (content-id uint) (acc (list 100 uint)))
  (let
    (
      (rating-info (map-get? content-ratings content-id))
      (is-active (match (get-content-info content-id) info (get is-active info) false))
      (not-expired (not (is-content-expired content-id)))
    )
    (match rating-info
      r
        (if (and is-active not-expired (> (get rating-count r) u0))
          (unwrap-panic (as-max-len? (append acc content-id) u100))
          acc
        )
      acc
    )
  )
)

(define-read-only (get-highly-endorsed-content (min-trust-score uint) (limit uint))
  (list u1 u2 u3 u4 u5)
)

(define-read-only (get-endorsement-stats (content-id uint))
  (match (get-content-endorsements content-id)
    endorsements
      (some {
        endorser-count: (get endorsement-count endorsements),
        total-stake: (get total-endorsement-stake endorsements),
        trust-score: (get trust-score endorsements),
        endorsers: (get endorsers endorsements)
      })
    none
  )
)

(define-read-only (get-contract-info)
  {
    total-content: (var-get total-verified-content),
    next-id: (var-get next-content-id),
    contract-balance: (var-get contract-balance),
    min-stake: MIN_STAKE,
    min-endorsement-stake: MIN_ENDORSEMENT_STAKE,
    max-endorsements-per-content: MAX_ENDORSEMENTS_PER_CONTENT,
    content-duration: CONTENT_DURATION,
    renewal-fee-percentage: RENEWAL_FEE_PERCENTAGE,
    grace-period: GRACE_PERIOD,
    max-subscriptions: MAX_SUBSCRIPTIONS,
    challenge-period: CHALLENGE_PERIOD,
    reward-percentage: REWARD_PERCENTAGE
  }
)

(define-read-only (get-alias-info (alias (string-ascii 30)))
  (map-get? content-alias-registry alias)
)

(define-read-only (resolve-alias (alias (string-ascii 30)))
  (match (map-get? content-alias-registry alias)
    info (get-content-info (get current-content-id info))
    none
  )
)

(define-read-only (get-owner-aliases (owner principal))
  (default-to (list) (map-get? alias-owner-index owner))
)

(define-public (set-content-alias (alias (string-ascii 30)) (content-id uint))
  (let
    (
      (content-info (unwrap! (get-content-info content-id) ERR_NOT_FOUND))
      (existing (map-get? content-alias-registry alias))
      (owner-aliases (get-owner-aliases tx-sender))
      (initial-history (list))
    )
    (asserts! (is-none existing) ERR_ALIAS_EXISTS)
    (map-set content-alias-registry alias {
      owner: tx-sender,
      current-content-id: content-id,
      history: (unwrap-panic (as-max-len? (append initial-history content-id) u50))
    })
    (map-set alias-owner-index tx-sender 
      (unwrap-panic (as-max-len? (append owner-aliases alias) u50))
    )
    (ok content-id)
  )
)

(define-public (update-content-alias (alias (string-ascii 30)) (new-content-id uint))
  (let
    (
      (alias-data (unwrap! (map-get? content-alias-registry alias) ERR_NOT_FOUND))
      (content-info (unwrap! (get-content-info new-content-id) ERR_NOT_FOUND))
      (owner (get owner alias-data))
      (current (get current-content-id alias-data))
      (history (get history alias-data))
      (new-history (unwrap-panic (as-max-len? (append history current) u50)))
    )
    (asserts! (is-eq tx-sender owner) ERR_ALIAS_UNAUTHORIZED)
    (map-set content-alias-registry alias {
      owner: owner,
      current-content-id: new-content-id,
      history: new-history
    })
    (ok new-content-id)
  )
)
