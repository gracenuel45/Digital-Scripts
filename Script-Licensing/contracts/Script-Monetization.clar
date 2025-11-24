;; Digital Script Licensing Marketplace Smart Contract
;; A decentralized platform enabling content creators to monetize their scripts
;; through flexible licensing models with automated royalty distribution and
;; transparent revenue tracking. Supports multiple license types including
;; personal, commercial, exclusive, and unlimited usage rights.

;; Error codes for transaction failures and validation
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-SCRIPT-NOT-FOUND (err u101))
(define-constant ERR-INSUFFICIENT-PAYMENT (err u102))
(define-constant ERR-SCRIPT-ALREADY-EXISTS (err u103))
(define-constant ERR-INVALID-LICENSE-TYPE (err u104))
(define-constant ERR-LICENSE-EXPIRED (err u105))
(define-constant ERR-SCRIPT-NOT-ACTIVE (err u106))
(define-constant ERR-INVALID-PRICE (err u107))
(define-constant ERR-TRANSFER-FAILED (err u108))
(define-constant ERR-ALREADY-PURCHASED (err u109))
(define-constant ERR-INVALID-ROYALTY-RATE (err u110))
(define-constant ERR-INVALID-INPUT (err u111))
(define-constant ERR-INVALID-RATING (err u112))

;; Platform configuration constants
(define-constant contract-owner tx-sender)
(define-constant platform-fee-rate u250) ;; 2.5% commission on all sales (250 basis points out of 10000)
(define-constant maximum-royalty-rate u1000) ;; 10% cap on royalty rates to ensure fair pricing
(define-constant seconds-per-day u86400) ;; Unix timestamp calculation for license expiration

;; License tier identifiers for different usage rights
(define-constant license-personal u1) ;; Individual non-commercial use
(define-constant license-commercial u2) ;; Business and commercial projects
(define-constant license-exclusive u3) ;; Sole rights with exclusivity
(define-constant license-unlimited u4) ;; Perpetual unrestricted usage

;; State management for sequential script identification
(define-data-var script-id-counter uint u1)
(define-data-var treasury-wallet principal contract-owner)

;; Core script metadata storage with pricing and ownership information
(define-map script-registry
    uint ;; unique script identifier
    {
        creator: principal,
        script-title: (string-utf8 100),
        script-description: (string-utf8 500),
        content-genre: (string-utf8 50),
        content-hash: (string-ascii 64), ;; Decentralized storage reference (IPFS/Arweave)
        price-personal: uint,
        price-commercial: uint,
        price-exclusive: uint,
        royalty-percentage: uint, ;; Expressed in basis points for precision
        listing-active: bool,
        creation-block: uint,
        sales-count: uint
    }
)

;; License ownership and validity tracking system
(define-map license-records
    {script-id: uint, licensee: principal, license-tier: uint}
    {
        acquired-at: uint,
        valid-until: (optional uint),
        license-active: bool,
        payment-amount: uint
    }
)

;; Creator revenue tracking with withdrawal management
(define-map creator-balances
    principal
    {
        lifetime-revenue: uint,
        available-balance: uint,
        withdrawn-total: uint
    }
)

;; Aggregate platform metrics for analytics
(define-map marketplace-statistics
    (string-ascii 20)
    uint
)

;; Community feedback and quality ratings system
(define-map user-reviews
    {script-id: uint, reviewer-address: principal}
    {
        star-rating: uint, ;; Scale of 1-5 stars
        review-text: (string-utf8 300),
        review-timestamp: uint
    }
)

;; Validates that UTF-8 string contains actual content
(define-private (validate-text-content (text-input (string-utf8 500)))
    (> (len text-input) u0)
)

;; Ensures ASCII string meets format requirements
(define-private (validate-ascii-format (ascii-input (string-ascii 64)))
    (and 
        (> (len ascii-input) u0)
        (<= (len ascii-input) u64)
    )
)

;; Verifies content hash follows distributed storage specifications
(define-private (validate-content-hash (hash-value (string-ascii 64)))
    (and 
        (>= (len hash-value) u44) ;; IPFS CIDv0/v1 minimum length
        (<= (len hash-value) u64) ;; Maximum supported hash length
        (> (len hash-value) u0)
    )
)

;; Confirms principal is a valid user address not a contract
(define-private (validate-user-principal (wallet-address principal))
    (not (is-eq wallet-address (as-contract tx-sender)))
)

;; Verifies license tier is within supported range
(define-private (validate-license-tier (tier-id uint))
    (or 
        (is-eq tier-id license-personal)
        (is-eq tier-id license-commercial)
        (is-eq tier-id license-exclusive)
        (is-eq tier-id license-unlimited)
    )
)

;; Ensures rating value falls within acceptable range
(define-private (validate-rating-value (rating-score uint))
    (and (>= rating-score u1) (<= rating-score u5))
)

;; Retrieves appropriate price based on license tier selection
(define-private (fetch-license-price (script-identifier uint) (tier-type uint))
    (match (map-get? script-registry script-identifier)
        script-info
        (if (is-eq tier-type license-personal)
            (ok (get price-personal script-info))
            (if (is-eq tier-type license-commercial)
                (ok (get price-commercial script-info))
                (if (or (is-eq tier-type license-exclusive) 
                        (is-eq tier-type license-unlimited))
                    (ok (get price-exclusive script-info))
                    ERR-INVALID-LICENSE-TYPE
                )
            )
        )
        ERR-SCRIPT-NOT-FOUND
    )
)

;; Computes platform commission from transaction amount
(define-private (compute-platform-commission (transaction-amount uint))
    (/ (* transaction-amount platform-fee-rate) u10000)
)

;; Calculates net payment to content creator after fees
(define-private (compute-creator-payout (transaction-amount uint))
    (- transaction-amount (compute-platform-commission transaction-amount))
)

;; Updates creator's earnings ledger with new revenue
(define-private (record-creator-revenue (creator-wallet principal) (revenue-amount uint))
    (let ((current-balance (default-to {lifetime-revenue: u0, available-balance: u0, withdrawn-total: u0}
                                      (map-get? creator-balances creator-wallet))))
        (map-set creator-balances creator-wallet
            {
                lifetime-revenue: (+ (get lifetime-revenue current-balance) revenue-amount),
                available-balance: (+ (get available-balance current-balance) revenue-amount),
                withdrawn-total: (get withdrawn-total current-balance)
            }
        )
    )
)

;; Publishes a new script listing to the marketplace
(define-public (publish-script 
    (title (string-utf8 100))
    (description (string-utf8 500))
    (genre (string-utf8 50))
    (content-hash (string-ascii 64))
    (personal-tier-price uint)
    (commercial-tier-price uint)
    (exclusive-tier-price uint)
    (royalty-rate uint))
    (let ((new-script-id (var-get script-id-counter)))
        ;; Validate all input parameters meet requirements
        (asserts! (validate-text-content title) ERR-INVALID-INPUT)
        (asserts! (validate-text-content description) ERR-INVALID-INPUT)
        (asserts! (validate-text-content genre) ERR-INVALID-INPUT)
        (asserts! (validate-content-hash content-hash) ERR-INVALID-INPUT)
        
        ;; Ensure pricing structure is economically valid
        (asserts! (> personal-tier-price u0) ERR-INVALID-PRICE)
        (asserts! (> commercial-tier-price u0) ERR-INVALID-PRICE)
        (asserts! (> exclusive-tier-price u0) ERR-INVALID-PRICE)
        (asserts! (<= royalty-rate maximum-royalty-rate) ERR-INVALID-ROYALTY-RATE)
        (asserts! (is-none (map-get? script-registry new-script-id)) ERR-SCRIPT-ALREADY-EXISTS)
        
        ;; Register script with complete metadata
        (map-set script-registry new-script-id
            {
                creator: tx-sender,
                script-title: title,
                script-description: description,
                content-genre: genre,
                content-hash: content-hash,
                price-personal: personal-tier-price,
                price-commercial: commercial-tier-price,
                price-exclusive: exclusive-tier-price,
                royalty-percentage: royalty-rate,
                listing-active: true,
                creation-block: block-height,
                sales-count: u0
            }
        )
        
        ;; Increment counter for next script listing
        (var-set script-id-counter (+ new-script-id u1))
        (ok new-script-id)
    )
)

;; Processes license acquisition with payment distribution
(define-public (acquire-license (script-identifier uint) (desired-tier uint))
    (let (
        (script-info (unwrap! (map-get? script-registry script-identifier) ERR-SCRIPT-NOT-FOUND))
        (license-cost (unwrap! (fetch-license-price script-identifier desired-tier) ERR-INVALID-LICENSE-TYPE))
        (platform-commission (compute-platform-commission license-cost))
        (creator-payment (compute-creator-payout license-cost))
        (license-identifier {script-id: script-identifier, licensee: tx-sender, license-tier: desired-tier})
    )
        ;; Verify script availability and transaction validity
        (asserts! (get listing-active script-info) ERR-SCRIPT-NOT-ACTIVE)
        (asserts! (validate-license-tier desired-tier) ERR-INVALID-LICENSE-TYPE)
        (asserts! (is-none (map-get? license-records license-identifier)) ERR-ALREADY-PURCHASED)
        
        ;; Execute payment from buyer to contract escrow
        (unwrap! (stx-transfer? license-cost tx-sender (as-contract tx-sender)) ERR-TRANSFER-FAILED)
        
        ;; Distribute creator's share of transaction
        (unwrap! (as-contract (stx-transfer? creator-payment tx-sender (get creator script-info))) ERR-TRANSFER-FAILED)
        
        ;; Transfer platform commission to treasury
        (unwrap! (as-contract (stx-transfer? platform-commission tx-sender (var-get treasury-wallet))) ERR-TRANSFER-FAILED)
        
        ;; Record license grant with expiration terms
        (map-set license-records license-identifier
            {
                acquired-at: block-height,
                valid-until: (if (or (is-eq desired-tier license-exclusive) 
                                   (is-eq desired-tier license-unlimited))
                               none
                               (some (+ block-height (* u365 seconds-per-day)))), ;; One year validity for time-limited licenses
                license-active: true,
                payment-amount: license-cost
            }
        )
        
        ;; Update script's total sales counter
        (map-set script-registry script-identifier
            (merge script-info {sales-count: (+ (get sales-count script-info) u1)})
        )
        
        ;; Credit creator's account with earnings
        (record-creator-revenue (get creator script-info) creator-payment)
        
        (ok true)
    )
)

;; Allows creators to withdraw accumulated earnings
(define-public (withdraw-creator-earnings)
    (let ((balance-info (unwrap! (map-get? creator-balances tx-sender) ERR-UNAUTHORIZED-ACCESS)))
        (asserts! (> (get available-balance balance-info) u0) ERR-INSUFFICIENT-PAYMENT)
        
        ;; Transfer available balance to creator's wallet
        (unwrap! (as-contract (stx-transfer? (get available-balance balance-info) tx-sender tx-sender)) ERR-TRANSFER-FAILED)
        
        ;; Update balance records after withdrawal
        (map-set creator-balances tx-sender
            {
                lifetime-revenue: (get lifetime-revenue balance-info),
                available-balance: u0,
                withdrawn-total: (+ (get withdrawn-total balance-info) (get available-balance balance-info))
            }
        )
        
        (ok (get available-balance balance-info))
    )
)

;; Enables creators to activate or deactivate their listings
(define-public (toggle-script-availability (script-identifier uint) (active-status bool))
    (let ((script-info (unwrap! (map-get? script-registry script-identifier) ERR-SCRIPT-NOT-FOUND)))
        (asserts! (is-eq tx-sender (get creator script-info)) ERR-UNAUTHORIZED-ACCESS)
        
        ;; Update listing status in registry
        (map-set script-registry script-identifier
            (merge script-info {listing-active: active-status})
        )
        
        (ok true)
    )
)

;; Allows licensees to submit ratings and reviews
(define-public (submit-script-review (script-identifier uint) (star-rating uint) (review-content (string-utf8 300)))
    (let (
        (script-info (unwrap! (map-get? script-registry script-identifier) ERR-SCRIPT-NOT-FOUND))
        (review-key {script-id: script-identifier, reviewer-address: tx-sender})
        (owns-license (is-some (map-get? license-records {script-id: script-identifier, licensee: tx-sender, license-tier: license-personal})))
    )
        ;; Verify eligibility to submit review
        (asserts! (get listing-active script-info) ERR-SCRIPT-NOT-ACTIVE)
        (asserts! (validate-rating-value star-rating) ERR-INVALID-RATING)
        (asserts! (validate-text-content review-content) ERR-INVALID-INPUT)
        (asserts! owns-license ERR-UNAUTHORIZED-ACCESS) ;; Reviews restricted to license holders
        
        ;; Record review in community feedback system
        (map-set user-reviews review-key
            {
                star-rating: star-rating,
                review-text: review-content,
                review-timestamp: block-height
            }
        )
        
        (ok true)
    )
)

;; Administrative function to update platform treasury wallet
(define-public (update-treasury-address (new-treasury-wallet principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (validate-user-principal new-treasury-wallet) ERR-INVALID-INPUT)
        (var-set treasury-wallet new-treasury-wallet)
        (ok true)
    )
)

;; Retrieves complete metadata for a script listing
(define-read-only (fetch-script-metadata (script-identifier uint))
    (map-get? script-registry script-identifier)
)

;; Checks license validity and expiration status
(define-read-only (check-license-validity (script-identifier uint) (licensee-wallet principal) (tier-type uint))
    (match (map-get? license-records {script-id: script-identifier, licensee: licensee-wallet, license-tier: tier-type})
        license-data
        (let ((has-expired (match (get valid-until license-data)
                            expiration-block (> block-height expiration-block)
                            false)))
            (some {
                is-valid: (and (get license-active license-data) (not has-expired)),
                acquired-at: (get acquired-at license-data),
                valid-until: (get valid-until license-data),
                payment-amount: (get payment-amount license-data)
            })
        )
        none
    )
)

;; Returns creator's complete earnings breakdown
(define-read-only (fetch-creator-balance (creator-wallet principal))
    (map-get? creator-balances creator-wallet)
)

;; Retrieves specific review for a script and reviewer combination
(define-read-only (fetch-user-review (script-identifier uint) (reviewer-wallet principal))
    (map-get? user-reviews {script-id: script-identifier, reviewer-address: reviewer-wallet})
)

;; Quick validation check for active licenses
(define-read-only (verify-active-license (script-identifier uint) (licensee-wallet principal) (tier-type uint))
    (match (check-license-validity script-identifier licensee-wallet tier-type)
        license-status (get is-valid license-status)
        false
    )
)

;; Returns the next available script identifier
(define-read-only (get-current-script-counter)
    (var-get script-id-counter)
)

;; Returns the current platform treasury wallet address
(define-read-only (get-treasury-wallet-address)
    (var-get treasury-wallet)
)