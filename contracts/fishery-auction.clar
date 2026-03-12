;; FishBid - Blockchain Fishery Auction System
;; A transparent fish market system enabling secure auctions

;; Contract Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-bid (err u103))
(define-constant err-auction-ended (err u104))
(define-constant err-auction-active (err u105))
(define-constant err-insufficient-payment (err u106))
(define-constant err-already-exists (err u107))
(define-constant err-invalid-params (err u108))

;; Platform fee percentage (2%)
(define-constant platform-fee-percent u2)

;; Minimum bid increment percentage (1%)
(define-constant min-bid-increment u1)

;; Data Variables
(define-data-var next-listing-id uint u1)
(define-data-var next-bid-id uint u1)
(define-data-var platform-earnings uint u0)

;; Data Maps

;; Seller registration and reputation
(define-map sellers
  { seller: principal }
  { 
    registered: bool,
    reputation-score: uint,
    total-sales: uint,
    registration-block: uint
  }
)

;; Fish listings with all auction details
(define-map fish-listings
  { listing-id: uint }
  {
    seller: principal,
    fish-species: (string-ascii 32),
    weight: uint,
    location: (string-ascii 64),
    quality-grade: (string-ascii 1),
    starting-price: uint,
    current-highest-bid: uint,
    highest-bidder: (optional principal),
    auction-end: uint,
    status: (string-ascii 10),
    created-at: uint
  }
)

;; Individual bid records
(define-map auction-bids
  { bid-id: uint }
  {
    listing-id: uint,
    bidder: principal,
    amount: uint,
    timestamp: uint,
    is-active: bool
  }
)

;; Track bids per listing for easy retrieval
(define-map listing-bids
  { listing-id: uint, bidder: principal }
  { 
    highest-bid: uint,
    bid-count: uint
  }
)

;; Platform statistics
(define-map platform-stats
  { key: (string-ascii 20) }
  { value: uint }
)

;; Seller Public Functions

;; Register as a fish seller
(define-public (register-seller)
  (let ((seller tx-sender))
    (match (map-get? sellers { seller: seller })
      some-seller (err err-already-exists)
      (begin
        (map-set sellers 
          { seller: seller }
          {
            registered: true,
            reputation-score: u100,
            total-sales: u0,
            registration-block: stacks-block-height
          }
        )
        (ok true)
      )
    )
  )
)

;; List fish for auction
(define-public (list-fish 
    (fish-species (string-ascii 32))
    (weight uint)
    (location (string-ascii 64))
    (quality-grade (string-ascii 1))
    (starting-price uint)
    (auction-duration uint))
  (let (
    (listing-id (var-get next-listing-id))
    (seller tx-sender)
    (auction-end (+ stacks-block-height auction-duration))
  )
    ;; Validate seller is registered
    (asserts! (is-seller-registered seller) err-unauthorized)
    ;; Validate parameters
    (asserts! (> weight u0) err-invalid-params)
    (asserts! (> starting-price u0) err-invalid-params)
    (asserts! (> auction-duration u0) err-invalid-params)
    (asserts! (or (is-eq quality-grade "A") (or (is-eq quality-grade "B") (is-eq quality-grade "C"))) err-invalid-params)
    
    ;; Create listing
    (map-set fish-listings
      { listing-id: listing-id }
      {
        seller: seller,
        fish-species: fish-species,
        weight: weight,
        location: location,
        quality-grade: quality-grade,
        starting-price: starting-price,
        current-highest-bid: u0,
        highest-bidder: none,
        auction-end: auction-end,
        status: "active",
        created-at: stacks-block-height
      }
    )
    
    ;; Update next listing ID
    (var-set next-listing-id (+ listing-id u1))
    
    ;; Update platform stats
    (update-platform-stat "total-listings" u1)
    
    (ok listing-id)
  )
)

;; Bidder Public Functions

;; Place bid on fish listing
(define-public (place-bid (listing-id uint) (bid-amount uint))
  (let (
    (bidder tx-sender)
    (bid-id (var-get next-bid-id))
  )
    (match (map-get? fish-listings { listing-id: listing-id })
      some-listing
      (let (
        (current-highest (get current-highest-bid some-listing))
        (auction-end (get auction-end some-listing))
        (starting-price (get starting-price some-listing))
        (required-bid (if (> current-highest u0)
                        (+ current-highest (/ (* current-highest min-bid-increment) u100))
                        starting-price))
      )
        ;; Validate auction is still active
        (asserts! (<= stacks-block-height auction-end) err-auction-ended)
        (asserts! (is-eq (get status some-listing) "active") err-auction-ended)
        
        ;; Validate bid amount
        (asserts! (>= bid-amount required-bid) err-invalid-bid)
        
        ;; Process payment (send STX to contract)
        (try! (stx-transfer? bid-amount bidder (as-contract tx-sender)))
        
        ;; Refund previous highest bidder if exists
        (match (get highest-bidder some-listing)
          some-previous-bidder
          (begin
            (try! (as-contract (stx-transfer? current-highest (as-contract tx-sender) some-previous-bidder)))
            true
          )
          true
        )
        
        ;; Update listing with new highest bid
        (map-set fish-listings
          { listing-id: listing-id }
          (merge some-listing {
            current-highest-bid: bid-amount,
            highest-bidder: (some bidder)
          })
        )
        
        ;; Record the bid
        (map-set auction-bids
          { bid-id: bid-id }
          {
            listing-id: listing-id,
            bidder: bidder,
            amount: bid-amount,
            timestamp: stacks-block-height,
            is-active: true
          }
        )
        
        ;; Update bidder's bid tracking
        (map-set listing-bids
          { listing-id: listing-id, bidder: bidder }
          {
            highest-bid: bid-amount,
            bid-count: (+ (default-to u0 (get bid-count (map-get? listing-bids { listing-id: listing-id, bidder: bidder }))) u1)
          }
        )
        
        ;; Update next bid ID
        (var-set next-bid-id (+ bid-id u1))
        
        ;; Update platform stats
        (update-platform-stat "total-bids" u1)
        
        (ok bid-id)
      )
      err-not-found
    )
  )
)

;; Finalize auction when it ends
(define-public (finalize-auction (listing-id uint))
  (match (map-get? fish-listings { listing-id: listing-id })
    some-listing
    (let (
      (auction-end (get auction-end some-listing))
      (highest-bid (get current-highest-bid some-listing))
      (seller (get seller some-listing))
    )
      ;; Validate auction has ended
      (asserts! (> stacks-block-height auction-end) err-auction-active)
      (asserts! (is-eq (get status some-listing) "active") err-auction-ended)
      
      (if (> highest-bid u0)
        ;; Auction had bids - process payment
        (let (
          (platform-fee (/ (* highest-bid platform-fee-percent) u100))
          (seller-amount (- highest-bid platform-fee))
        )
          ;; Transfer payment to seller
          (try! (as-contract (stx-transfer? seller-amount (as-contract tx-sender) seller)))
          
          ;; Collect platform fee
          (var-set platform-earnings (+ (var-get platform-earnings) platform-fee))
          
          ;; Update seller reputation and stats
          (update-seller-stats seller highest-bid)
          
          ;; Mark listing as sold
          (map-set fish-listings
            { listing-id: listing-id }
            (merge some-listing { status: "sold" })
          )
          
          ;; Update platform stats
          (update-platform-stat "total-sales" u1)
          (update-platform-stat "total-volume" highest-bid)
          
          (ok "sold")
        )
        ;; No bids - mark as expired
        (begin
          (map-set fish-listings
            { listing-id: listing-id }
            (merge some-listing { status: "expired" })
          )
          (ok "expired")
        )
      )
    )
    err-not-found
  )
)

;; Emergency functions (owner only)

;; Cancel auction (emergency only)
(define-public (cancel-auction (listing-id uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (match (map-get? fish-listings { listing-id: listing-id })
      some-listing
      (let (
        (highest-bid (get current-highest-bid some-listing))
        (highest-bidder (get highest-bidder some-listing))
      )
        ;; Refund highest bidder if exists
        (match highest-bidder
          some-bidder
          (try! (as-contract (stx-transfer? highest-bid (as-contract tx-sender) some-bidder)))
          true
        )
        
        ;; Mark as cancelled
        (map-set fish-listings
          { listing-id: listing-id }
          (merge some-listing { status: "cancelled" })
        )
        
        (ok true)
      )
      err-not-found
    )
  )
)

;; Withdraw platform earnings (owner only)
(define-public (withdraw-platform-earnings (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= amount (var-get platform-earnings)) err-insufficient-payment)
    
    (try! (as-contract (stx-transfer? amount (as-contract tx-sender) contract-owner)))
    (var-set platform-earnings (- (var-get platform-earnings) amount))
    
    (ok amount)
  )
)

;; Read-Only Functions

;; Get listing details
(define-read-only (get-listing-details (listing-id uint))
  (map-get? fish-listings { listing-id: listing-id })
)

;; Get seller info
(define-read-only (get-seller-info (seller principal))
  (map-get? sellers { seller: seller })
)

;; Get auction status
(define-read-only (get-auction-status (listing-id uint))
  (match (map-get? fish-listings { listing-id: listing-id })
    some-listing
    (let (
      (auction-end (get auction-end some-listing))
      (status (get status some-listing))
    )
      (ok {
        is-active: (and (is-eq status "active") (<= stacks-block-height auction-end)),
        status: status,
        blocks-remaining: (if (<= stacks-block-height auction-end) (- auction-end stacks-block-height) u0)
      })
    )
    err-not-found
  )
)

;; Get highest bid info
(define-read-only (get-highest-bid (listing-id uint))
  (match (map-get? fish-listings { listing-id: listing-id })
    some-listing
    (ok {
      amount: (get current-highest-bid some-listing),
      bidder: (get highest-bidder some-listing)
    })
    err-not-found
  )
)

;; Get seller reputation
(define-read-only (get-seller-reputation (seller principal))
  (match (map-get? sellers { seller: seller })
    some-seller (ok (get reputation-score some-seller))
    err-not-found
  )
)

;; Get platform statistics
(define-read-only (get-platform-stats)
  (ok {
    total-listings: (default-to u0 (get value (map-get? platform-stats { key: "total-listings" }))),
    total-bids: (default-to u0 (get value (map-get? platform-stats { key: "total-bids" }))),
    total-sales: (default-to u0 (get value (map-get? platform-stats { key: "total-sales" }))),
    total-volume: (default-to u0 (get value (map-get? platform-stats { key: "total-volume" }))),
    platform-earnings: (var-get platform-earnings)
  })
)

;; Private Functions

;; Check if seller is registered
(define-private (is-seller-registered (seller principal))
  (match (map-get? sellers { seller: seller })
    some-seller (get registered some-seller)
    false
  )
)

;; Update seller statistics after successful sale
(define-private (update-seller-stats (seller principal) (sale-amount uint))
  (match (map-get? sellers { seller: seller })
    some-seller
    (let (
      (new-total-sales (+ (get total-sales some-seller) u1))
      (reputation-boost (if (< new-total-sales u10) u5 u2))
      (current-reputation (get reputation-score some-seller))
      (new-reputation (if (> (+ current-reputation reputation-boost) u1000) u1000 (+ current-reputation reputation-boost)))
    )
      (map-set sellers
        { seller: seller }
        (merge some-seller {
          total-sales: new-total-sales,
          reputation-score: new-reputation
        })
      )
      true
    )
    false
  )
)

;; Update platform statistics
(define-private (update-platform-stat (stat-key (string-ascii 20)) (increment uint))
  (let (
    (current-value (default-to u0 (get value (map-get? platform-stats { key: stat-key }))))
  )
    (map-set platform-stats
      { key: stat-key }
      { value: (+ current-value increment) }
    )
  )
)

;; title: fishery-auction
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

