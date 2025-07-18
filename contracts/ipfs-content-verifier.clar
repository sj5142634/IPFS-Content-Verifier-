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

(define-constant MIN_STAKE u1000000)
(define-constant CHALLENGE_PERIOD u144)
(define-constant REWARD_PERCENTAGE u10)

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
    is-active: bool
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
      is-active: true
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

(define-read-only (get-contract-info)
  {
    total-content: (var-get total-verified-content),
    next-id: (var-get next-content-id),
    contract-balance: (var-get contract-balance),
    min-stake: MIN_STAKE,
    challenge-period: CHALLENGE_PERIOD,
    reward-percentage: REWARD_PERCENTAGE
  }
)
