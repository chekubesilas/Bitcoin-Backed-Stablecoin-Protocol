;; Bitcoin-Backed Stablecoin Protocol (BTCS)
;; Robust implementation with collateral management, minting, burning, and stability mechanisms

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant DECIMALS u8)
(define-constant MAX-SUPPLY u1000000000000)
(define-constant MIN-COLLATERAL-RATIO u15000)
(define-constant STABILITY-FEE u50)

;; Error codes
(define-constant ERR-UNAUTHORIZED (err u1))
(define-constant ERR-INSUFFICIENT-BALANCE (err u2))
(define-constant ERR-INSUFFICIENT-COLLATERAL (err u3))
(define-constant ERR-INVALID-AMOUNT (err u4))
(define-constant ERR-MAX-SUPPLY-EXCEEDED (err u5))
(define-constant ERR-PRICE-FEED-ERROR (err u6))
(define-constant ERR-TRANSFER-FAILED (err u7))
(define-constant ERR-PAUSED (err u100))
(define-constant ERR-SAME-RECIPIENT (err u101))
(define-constant ERR-INSUFFICIENT-ALLOWANCE (err u102))
(define-constant ERR-LIQUIDATION-FAILED (err u103))

;; Data structures
(define-map balances principal uint)
(define-map collateral principal uint)
(define-map debt principal uint)
(define-map allowances {owner: principal, spender: principal} uint)
(define-map liquidation-queue principal {collateral: uint, debt: uint, timestamp: uint})

;; State variables
(define-data-var total-supply uint u0)
(define-data-var total-collateral uint u0)
(define-data-var total-debt uint u0)
(define-data-var stability-pool uint u0)
(define-data-var paused bool false)
(define-data-var btc-price uint u50000000000)

;; Token metadata
(define-data-var token-name (string-ascii 32) "Bitcoin Stablecoin")
(define-data-var token-symbol (string-ascii 10) "BTCS")

;; ============ Core Token Functions ============

;; Mint new stablecoins against BTC collateral
(define-public (mint (amount uint) (collateral-amount uint))
  (let ((sender tx-sender)
        (current-debt (default-to u0 (map-get? debt sender)))
        (current-collateral (default-to u0 (map-get? collateral sender)))
        (new-debt (+ current-debt amount))
        (new-collateral (+ current-collateral collateral-amount))
        (current-price (var-get btc-price))
        (collateral-value (/ (* new-collateral current-price) u100000000)))
    
    (asserts! (not (var-get paused)) ERR-PAUSED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (> collateral-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (<= (+ (var-get total-supply) amount) MAX-SUPPLY) ERR-MAX-SUPPLY-EXCEEDED)
    (asserts! (>= (* collateral-value u10000) (* new-debt MIN-COLLATERAL-RATIO)) ERR-INSUFFICIENT-COLLATERAL)
    
    (map-set debt sender new-debt)
    (map-set collateral sender new-collateral)
    (var-set total-debt (+ (var-get total-debt) amount))
    (var-set total-collateral (+ (var-get total-collateral) collateral-amount))
    (var-set total-supply (+ (var-get total-supply) amount))
    
    (let ((current-balance (default-to u0 (map-get? balances sender))))
      (map-set balances sender (+ current-balance amount)))
    
    (ok true)))

;; Burn stablecoins and withdraw collateral
(define-public (burn (amount uint))
  (let ((sender tx-sender)
        (current-balance (default-to u0 (map-get? balances sender)))
        (current-debt (default-to u0 (map-get? debt sender)))
        (current-collateral (default-to u0 (map-get? collateral sender)))
        (collateral-to-return (/ (* current-collateral amount) current-debt)))
    
    (asserts! (not (var-get paused)) ERR-PAUSED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= current-balance amount) ERR-INSUFFICIENT-BALANCE)
    (asserts! (> current-debt u0) ERR-INVALID-AMOUNT)
    
    (map-set balances sender (- current-balance amount))
    (map-set debt sender (- current-debt amount))
    (map-set collateral sender (- current-collateral collateral-to-return))
    (var-set total-supply (- (var-get total-supply) amount))
    (var-set total-debt (- (var-get total-debt) amount))
    (var-set total-collateral (- (var-get total-collateral) collateral-to-return))
    
    (ok collateral-to-return)))

;; ============ Transfer Functions ============

;; Transfer tokens between accounts
(define-public (transfer (recipient principal) (amount uint))
  (let ((sender tx-sender)
        (sender-balance (default-to u0 (map-get? balances sender))))
    
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= sender-balance amount) ERR-INSUFFICIENT-BALANCE)
    (asserts! (not (is-eq sender recipient)) ERR-SAME-RECIPIENT)
    
    (map-set balances sender (- sender-balance amount))
    (let ((recipient-balance (default-to u0 (map-get? balances recipient))))
      (map-set balances recipient (+ recipient-balance amount)))
    
    (ok true)))

;; Fixed approve function - removed extra argument issue
(define-public (approve (spender principal) (amount uint))
  (begin
    (map-set allowances {owner: tx-sender, spender: spender} amount)
    (ok true)))

;; Transfer from approved account
(define-public (transfer-from (owner principal) (recipient principal) (amount uint))
  (let ((allowance (default-to u0 (map-get? allowances {owner: owner, spender: tx-sender})))
        (owner-balance (default-to u0 (map-get? balances owner))))
    
    (asserts! (>= allowance amount) ERR-INSUFFICIENT-ALLOWANCE)
    (asserts! (>= owner-balance amount) ERR-INSUFFICIENT-BALANCE)
    
    (map-set allowances {owner: owner, spender: tx-sender} (- allowance amount))
    (map-set balances owner (- owner-balance amount))
    (let ((recipient-balance (default-to u0 (map-get? balances recipient))))
      (map-set balances recipient (+ recipient-balance amount)))
    
    (ok true)))

;; ============ Liquidation Functions ============

;; Liquidate undercollateralized positions
(define-public (liquidate (target principal))
  (let ((target-debt (default-to u0 (map-get? debt target)))
        (target-collateral (default-to u0 (map-get? collateral target)))
        (current-price (var-get btc-price))
        (collateral-value (/ (* target-collateral current-price) u100000000)))
    
    (asserts! (> target-debt u0) ERR-INVALID-AMOUNT)
    (asserts! (< (* collateral-value u10000) (* target-debt MIN-COLLATERAL-RATIO)) ERR-LIQUIDATION-FAILED)
    
    (map-set liquidation-queue target {
      collateral: target-collateral,
      debt: target-debt,
      timestamp: block-height
    })
    
    (map-set debt target u0)
    (map-set collateral target u0)
    (var-set total-debt (- (var-get total-debt) target-debt))
    (var-set total-collateral (- (var-get total-collateral) target-collateral))
    
    (ok true)))

;; ============ View Functions ============

;; Get balance of account
(define-read-only (get-balance (account principal))
  (ok (default-to u0 (map-get? balances account))))

;; Get collateral of account
(define-read-only (get-collateral (account principal))
  (ok (default-to u0 (map-get? collateral account))))

;; Get debt of account
(define-read-only (get-debt (account principal))
  (ok (default-to u0 (map-get? debt account))))

;; Get collateral ratio
(define-read-only (get-collateral-ratio (account principal))
  (let ((account-debt (default-to u0 (map-get? debt account)))
        (account-collateral (default-to u0 (map-get? collateral account)))
        (current-price (var-get btc-price)))
    
    (if (is-eq account-debt u0)
      (ok u0)
      (ok (/ (* (* account-collateral current-price) u10000) (* account-debt u100000000))))))

;; Get total supply
(define-read-only (get-total-supply)
  (ok (var-get total-supply)))

;; Get total debt
(define-read-only (get-total-debt)
  (ok (var-get total-debt)))

;; Get total collateral
(define-read-only (get-total-collateral)
  (ok (var-get total-collateral)))

;; Get current BTC price
(define-read-only (get-btc-price)
  (ok (var-get btc-price)))

;; ============ Admin Functions ============

;; Update BTC price (admin only)
(define-public (update-btc-price (new-price uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (> new-price u0) ERR-INVALID-AMOUNT)
    (var-set btc-price new-price)
    (ok true)))

;; Pause/unpause contract
(define-public (set-pause (pause-state bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (var-set paused pause-state)
    (ok true)))

;; Withdraw stability fees
(define-public (withdraw-fees (amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (let ((pool-balance (var-get stability-pool)))
      (asserts! (>= pool-balance amount) ERR-INSUFFICIENT-BALANCE)
      (var-set stability-pool (- pool-balance amount))
      (ok true))))
