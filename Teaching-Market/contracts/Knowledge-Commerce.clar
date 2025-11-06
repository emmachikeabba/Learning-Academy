;; Digital Learning Content Marketplace Smart Contract
;; A blockchain-based platform that connects educators with learners by enabling the 
;; publication, discovery, and purchase of digital educational materials. The contract 
;; handles automated payment distribution, time-limited access control, and transparent 
;; commission management for all marketplace transactions.

(define-constant contract-owner tx-sender)

;; Error codes returned when operations fail
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-RESOURCE-NOT-FOUND (err u101))
(define-constant ERR-DUPLICATE-ENTRY (err u102))
(define-constant ERR-PERMISSION-DENIED (err u103))
(define-constant ERR-INSUFFICIENT-FUNDS (err u104))
(define-constant ERR-INVALID-PRICE (err u105))
(define-constant ERR-CONTENT-UNAVAILABLE (err u106))
(define-constant ERR-INVALID-INPUT (err u107))

;; Platform operational limits and configuration
(define-constant max-content-per-creator u100)
(define-constant access-validity-blocks u90000)
(define-constant commission-base-points u10000)
(define-constant max-commission-basis-points u2500)

;; Core registry storing all published educational content metadata
(define-map content-registry
  { content-id: uint }
  {
    creator-address: principal,
    content-title: (string-ascii 100),
    content-description: (string-utf8 500),
    price-microstacks: uint,
    topic-category: (string-ascii 50),
    published-at-block: uint,
    currently-available: bool
  }
)

;; Reverse index mapping creators to their published content IDs
(define-map creator-content-index
  { creator-address: principal }
  { content-ids: (list 100 uint) }
)

;; Purchase records tracking student access rights and expiration
(define-map student-access-records
  { student-address: principal, content-id: uint }
  { acquired-at-block: uint, expires-at-block: uint }
)

;; Reverse index mapping students to their purchased content IDs
(define-map student-content-index
  { student-address: principal }
  { owned-content-ids: (list 100 uint) }
)

;; Platform commission rate stored in basis points for precise calculation
(define-data-var commission-rate-basis-points uint u250)

;; Auto-incrementing identifier for newly published content
(define-data-var current-content-id uint u1)

;; Generates and returns the next available unique content identifier
(define-private (get-next-content-id)
  (let
    ((new-id (var-get current-content-id)))
    (begin
      (var-set current-content-id (+ new-id u1))
      new-id
    )
  )
)

;; Calculates the platform commission amount from a given total price
(define-private (calculate-commission-amount (total-price uint))
  (/ (* total-price (var-get commission-rate-basis-points)) commission-base-points)
)

;; Safely appends a content ID to an existing list with overflow protection
(define-private (add-content-to-list (content-id uint) (current-list (list 100 uint)))
  (if (>= (len current-list) u99)
    current-list
    (unwrap! (as-max-len? (append current-list content-id) u100) current-list)
  )
)

;; Validates that title meets minimum and maximum length requirements
(define-private (validate-title (title (string-ascii 100)))
  (and
    (> (len title) u0)
    (<= (len title) u100)
  )
)

;; Validates that description meets minimum and maximum length requirements
(define-private (validate-description (description (string-utf8 500)))
  (and
    (> (len description) u0)
    (<= (len description) u500)
  )
)

;; Validates that category meets minimum and maximum length requirements
(define-private (validate-category (category (string-ascii 50)))
  (and
    (> (len category) u0)
    (<= (len category) u50)
  )
)

;; Confirms that content ID exists in the system registry
(define-private (validate-content-id (content-id uint))
  (and
    (> content-id u0)
    (< content-id (var-get current-content-id))
  )
)

;; Checks whether a student has purchased specific content
(define-read-only (check-purchase-exists (student-address principal) (content-id uint))
  (is-some (map-get? student-access-records { student-address: student-address, content-id: content-id }))
)

;; Verifies if content is currently available for purchase
(define-read-only (check-content-availability (content-id uint))
  (match (map-get? content-registry { content-id: content-id })
    content-data (get currently-available content-data)
    false
  )
)

;; Retrieves all stored information for a specific content item
(define-read-only (fetch-content-info (content-id uint))
  (map-get? content-registry { content-id: content-id })
)

;; Retrieves list of all content IDs published by a creator
(define-read-only (fetch-creator-content (creator-address principal))
  (map-get? creator-content-index { creator-address: creator-address })
)

;; Retrieves list of all content IDs owned by a student
(define-read-only (fetch-student-library (student-address principal))
  (map-get? student-content-index { student-address: student-address })
)

;; Retrieves purchase and access information for a specific transaction
(define-read-only (fetch-access-details (student-address principal) (content-id uint))
  (map-get? student-access-records { student-address: student-address, content-id: content-id })
)

;; Determines if student currently has valid access to content
(define-read-only (verify-active-access (student-address principal) (content-id uint))
  (let
    ((access-info (map-get? student-access-records { student-address: student-address, content-id: content-id })))
    
    (match access-info
      access-record (>= (get expires-at-block access-record) block-height)
      false)
  )
)

;; Creates and publishes new educational content to the marketplace
(define-public (create-content 
                (title (string-ascii 100)) 
                (description (string-utf8 500)) 
                (price uint) 
                (category (string-ascii 50)))
  (let
    (
      (new-content-id (get-next-content-id))
    )
    ;; Ensure all input fields meet validation requirements
    (asserts! (validate-title title) ERR-INVALID-INPUT)
    (asserts! (validate-description description) ERR-INVALID-INPUT)
    (asserts! (validate-category category) ERR-INVALID-INPUT)
    (asserts! (> price u0) ERR-INVALID-PRICE)
    
    ;; Register content in main storage map
    (map-set content-registry
      { content-id: new-content-id }
      {
        creator-address: tx-sender,
        content-title: title,
        content-description: description,
        price-microstacks: price,
        topic-category: category,
        published-at-block: block-height,
        currently-available: true
      }
    )
    
    ;; Add content ID to creator's index for easy retrieval
    (match (map-get? creator-content-index { creator-address: tx-sender })
      existing-index (map-set creator-content-index 
                      { creator-address: tx-sender }
                      { content-ids: (add-content-to-list new-content-id (get content-ids existing-index)) })
      (map-set creator-content-index
        { creator-address: tx-sender }
        { content-ids: (list new-content-id) })
    )
    
    (ok new-content-id)
  )
)

;; Allows creator to update details of their published content
(define-public (update-content 
                (content-id uint) 
                (new-title (string-ascii 100)) 
                (new-description (string-utf8 500)) 
                (new-price uint) 
                (new-category (string-ascii 50)))
  (let
    ((existing-content (map-get? content-registry { content-id: content-id })))
    
    ;; Validate all inputs and verify content exists
    (asserts! (validate-content-id content-id) ERR-INVALID-INPUT)
    (asserts! (validate-title new-title) ERR-INVALID-INPUT)
    (asserts! (validate-description new-description) ERR-INVALID-INPUT)
    (asserts! (validate-category new-category) ERR-INVALID-INPUT)
    (asserts! (> new-price u0) ERR-INVALID-PRICE)
    (asserts! (is-some existing-content) ERR-RESOURCE-NOT-FOUND)
    
    (let ((content-data (unwrap-panic existing-content)))
      ;; Ensure only content creator can modify their content
      (asserts! (is-eq (get creator-address content-data) tx-sender) ERR-PERMISSION-DENIED)
      
      ;; Update content with new information while preserving immutable fields
      (map-set content-registry
        { content-id: content-id }
        {
          creator-address: (get creator-address content-data),
          content-title: new-title,
          content-description: new-description,
          price-microstacks: new-price,
          topic-category: new-category,
          published-at-block: (get published-at-block content-data),
          currently-available: (get currently-available content-data)
        })
      
      (ok true)
    )
  )
)

;; Deactivates content making it unavailable for new purchases
(define-public (deactivate-content (content-id uint))
  (let
    ((existing-content (map-get? content-registry { content-id: content-id })))
    
    (asserts! (validate-content-id content-id) ERR-INVALID-INPUT)
    (asserts! (is-some existing-content) ERR-RESOURCE-NOT-FOUND)
    
    (let ((content-data (unwrap-panic existing-content)))
      ;; Allow creator or contract owner to deactivate content
      (asserts! (or 
                  (is-eq (get creator-address content-data) tx-sender)
                  (is-eq tx-sender contract-owner)
                ) 
                ERR-PERMISSION-DENIED)
      
      ;; Update availability flag while preserving all other data
      (map-set content-registry
        { content-id: content-id }
        {
          creator-address: (get creator-address content-data),
          content-title: (get content-title content-data),
          content-description: (get content-description content-data),
          price-microstacks: (get price-microstacks content-data),
          topic-category: (get topic-category content-data),
          published-at-block: (get published-at-block content-data),
          currently-available: false
        })
      
      (ok true)
    )
  )
)

;; Executes content purchase with automatic payment distribution
(define-public (acquire-content (content-id uint))
  (let
    (
      (existing-content (map-get? content-registry { content-id: content-id }))
    )
    
    (asserts! (validate-content-id content-id) ERR-INVALID-INPUT)
    (asserts! (is-some existing-content) ERR-RESOURCE-NOT-FOUND)
    
    (let 
      (
        (content-data (unwrap-panic existing-content))
      )
      
      ;; Verify content is available for purchase
      (asserts! (get currently-available content-data) ERR-CONTENT-UNAVAILABLE)
      
      (let
        (
          (creator-wallet (get creator-address content-data))
          (total-price (get price-microstacks content-data))
          (commission-amount (calculate-commission-amount total-price))
          (creator-earnings (- total-price commission-amount))
          (access-expiry (+ block-height access-validity-blocks))
        )
        
        ;; Transfer payment portion to content creator
        (let ((creator-transfer (stx-transfer? creator-earnings tx-sender creator-wallet)))
          (asserts! (is-ok creator-transfer) ERR-INSUFFICIENT-FUNDS)
          
          ;; Transfer commission to platform owner
          (let ((platform-transfer (stx-transfer? commission-amount tx-sender contract-owner)))
            (asserts! (is-ok platform-transfer) ERR-INSUFFICIENT-FUNDS)
            
            ;; Create access record with expiration timestamp
            (map-set student-access-records
              { student-address: tx-sender, content-id: content-id }
              { acquired-at-block: block-height, expires-at-block: access-expiry }
            )
            
            ;; Add content to student's owned content index
            (match (map-get? student-content-index { student-address: tx-sender })
              existing-index (map-set student-content-index 
                                { student-address: tx-sender }
                                { owned-content-ids: (add-content-to-list content-id (get owned-content-ids existing-index)) })
              (map-set student-content-index
                { student-address: tx-sender }
                { owned-content-ids: (list content-id) })
            )
            
            (ok true)
          )
        )
      )
    )
  )
)

;; Renews access period for previously purchased content
(define-public (renew-content-access (content-id uint))
  (let
    (
      (existing-access (map-get? student-access-records { student-address: tx-sender, content-id: content-id }))
      (existing-content (map-get? content-registry { content-id: content-id }))
    )
    
    (asserts! (validate-content-id content-id) ERR-INVALID-INPUT)
    (asserts! (is-some existing-access) ERR-RESOURCE-NOT-FOUND)
    (asserts! (is-some existing-content) ERR-RESOURCE-NOT-FOUND)
    
    (let 
      (
        (access-record (unwrap-panic existing-access))
        (content-data (unwrap-panic existing-content))
      )
      
      ;; Verify content is still available for renewal
      (asserts! (get currently-available content-data) ERR-CONTENT-UNAVAILABLE)
      
      (let
        (
          (creator-wallet (get creator-address content-data))
          (renewal-price (get price-microstacks content-data))
          (commission-amount (calculate-commission-amount renewal-price))
          (creator-earnings (- renewal-price commission-amount))
          (current-expiry (get expires-at-block access-record))
          (new-expiry (+ current-expiry access-validity-blocks))
        )
        
        ;; Process renewal payment to creator
        (let ((creator-transfer (stx-transfer? creator-earnings tx-sender creator-wallet)))
          (asserts! (is-ok creator-transfer) ERR-INSUFFICIENT-FUNDS)
          
          ;; Process renewal commission to platform
          (let ((platform-transfer (stx-transfer? commission-amount tx-sender contract-owner)))
            (asserts! (is-ok platform-transfer) ERR-INSUFFICIENT-FUNDS)
            
            ;; Extend access expiration date
            (map-set student-access-records
              { student-address: tx-sender, content-id: content-id }
              { 
                acquired-at-block: (get acquired-at-block access-record),
                expires-at-block: new-expiry 
              }
            )
            
            (ok true)
          )
        )
      )
    )
  )
)

;; Updates platform commission rate with validation
(define-public (adjust-commission-rate (new-rate-basis-points uint))
  (begin
    ;; Restrict function to contract owner only
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (<= new-rate-basis-points max-commission-basis-points) ERR-INVALID-PRICE)
    (var-set commission-rate-basis-points new-rate-basis-points)
    (ok true)
  )
)

;; Allows contract owner to withdraw accumulated platform fees
(define-public (withdraw-fees (withdrawal-amount uint))
  (begin
    ;; Verify caller is contract owner
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
    ;; Ensure sufficient balance exists for withdrawal
    (asserts! (<= withdrawal-amount (stx-get-balance (as-contract tx-sender))) ERR-INSUFFICIENT-FUNDS)
    (as-contract (stx-transfer? withdrawal-amount tx-sender contract-owner))
  )
)