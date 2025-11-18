(define-non-fungible-token game-piece uint)

(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_OWNER (err u100))
(define-constant ERR_NOT_AUTHORIZED (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_NOT_FOUND (err u103))
(define-constant ERR_SESSION_FULL (err u104))
(define-constant ERR_SESSION_NOT_ACTIVE (err u105))
(define-constant ERR_INVALID_PIECE_TYPE (err u106))

(define-constant RARITY_COMMON u1)
(define-constant RARITY_RARE u2) 
(define-constant RARITY_LEGENDARY u3)
(define-constant ERR_INVALID_RARITY (err u107))

(define-constant ERR_NOT_FOR_SALE (err u108))
(define-constant ERR_INSUFFICIENT_PAYMENT (err u109))
(define-constant ERR_ALREADY_LISTED (err u110))
(define-constant ERR_INVALID_PRICE (err u111))

(define-data-var legendary-piece-count uint u0)
(define-data-var rare-piece-count uint u0)

(define-data-var next-piece-id uint u1)
(define-data-var next-session-id uint u1)

(define-data-var next-rental-id uint u1)

(define-constant ERR_NOT_RENTAL_OWNER (err u112))
(define-constant ERR_RENTAL_NOT_AVAILABLE (err u113))
(define-constant ERR_RENTAL_NOT_EXPIRED (err u114))
(define-constant ERR_ALREADY_RENTED (err u115))
(define-constant ERR_INVALID_DURATION (err u116))

(define-map piece-metadata uint {
    piece-type: (string-ascii 32),
    color: (string-ascii 16),
    game-type: (string-ascii 32),
    created-at: uint
})

(define-map game-sessions uint {
    creator: principal,
    game-type: (string-ascii 32),
    max-players: uint,
    current-players: uint,
    status: (string-ascii 16),
    created-at: uint
})

(define-map session-players {session-id: uint, player: principal} bool)
(define-map player-piece-count principal uint)

(define-public (mint-piece (piece-type (string-ascii 32)) (color (string-ascii 16)) (game-type (string-ascii 32)))
    (let ((piece-id (var-get next-piece-id)))
        (asserts! (>= (len piece-type) u1) ERR_INVALID_PIECE_TYPE)
        (try! (nft-mint? game-piece piece-id tx-sender))
        (map-set piece-metadata piece-id {
            piece-type: piece-type,
            color: color,
            game-type: game-type,
            created-at: stacks-block-height
        })
        (var-set next-piece-id (+ piece-id u1))
        (map-set player-piece-count tx-sender 
            (+ (default-to u0 (map-get? player-piece-count tx-sender)) u1))
        (ok piece-id)
    )
)

(define-public (transfer-piece (piece-id uint) (recipient principal))
    (begin
        (asserts! (is-eq (some tx-sender) (nft-get-owner? game-piece piece-id)) ERR_NOT_AUTHORIZED)
        (try! (nft-transfer? game-piece piece-id tx-sender recipient))
        (map-set player-piece-count tx-sender 
            (- (default-to u0 (map-get? player-piece-count tx-sender)) u1))
        (map-set player-piece-count recipient 
            (+ (default-to u0 (map-get? player-piece-count recipient)) u1))
        (ok true)
    )
)

(define-public (create-game-session (game-type (string-ascii 32)) (max-players uint))
    (let ((session-id (var-get next-session-id)))
        (asserts! (> max-players u0) ERR_NOT_AUTHORIZED)
        (asserts! (<= max-players u8) ERR_NOT_AUTHORIZED)
        (asserts! (has-required-pieces tx-sender game-type) ERR_NOT_AUTHORIZED)
        (map-set game-sessions session-id {
            creator: tx-sender,
            game-type: game-type,
            max-players: max-players,
            current-players: u1,
            status: "active",
            created-at: stacks-block-height
        })
        (map-set session-players {session-id: session-id, player: tx-sender} true)
        (var-set next-session-id (+ session-id u1))
        (ok session-id)
    )
)

(define-public (join-game-session (session-id uint))
    (let ((session (unwrap! (map-get? game-sessions session-id) ERR_NOT_FOUND)))
        (asserts! (is-eq (get status session) "active") ERR_SESSION_NOT_ACTIVE)
        (asserts! (< (get current-players session) (get max-players session)) ERR_SESSION_FULL)
        (asserts! (not (default-to false (map-get? session-players {session-id: session-id, player: tx-sender}))) ERR_ALREADY_EXISTS)
        (asserts! (has-required-pieces tx-sender (get game-type session)) ERR_NOT_AUTHORIZED)
        
        (map-set session-players {session-id: session-id, player: tx-sender} true)
        (map-set game-sessions session-id (merge session {current-players: (+ (get current-players session) u1)}))
        (ok true)
    )
)

(define-public (leave-game-session (session-id uint))
    (let ((session (unwrap! (map-get? game-sessions session-id) ERR_NOT_FOUND)))
        (asserts! (default-to false (map-get? session-players {session-id: session-id, player: tx-sender})) ERR_NOT_FOUND)
        
        (map-delete session-players {session-id: session-id, player: tx-sender})
        (if (> (get current-players session) u1)
            (map-set game-sessions session-id (merge session {current-players: (- (get current-players session) u1)}))
            (map-set game-sessions session-id (merge session {status: "inactive", current-players: u0}))
        )
        (ok true)
    )
)

(define-public (end-game-session (session-id uint))
    (let ((session (unwrap! (map-get? game-sessions session-id) ERR_NOT_FOUND)))
        (asserts! (is-eq tx-sender (get creator session)) ERR_NOT_AUTHORIZED)
        (map-set game-sessions session-id (merge session {status: "ended"}))
        (ok true)
    )
)

(define-read-only (get-piece-owner (piece-id uint))
    (nft-get-owner? game-piece piece-id)
)

(define-read-only (get-piece-metadata (piece-id uint))
    (map-get? piece-metadata piece-id)
)

(define-read-only (get-session-info (session-id uint))
    (map-get? game-sessions session-id)
)

(define-read-only (is-player-in-session (session-id uint) (player principal))
    (default-to false (map-get? session-players {session-id: session-id, player: player}))
)

(define-read-only (get-player-piece-count (player principal))
    (default-to u0 (map-get? player-piece-count player))
)

(define-read-only (get-total-pieces)
    (- (var-get next-piece-id) u1)
)

(define-read-only (get-total-sessions)
    (- (var-get next-session-id) u1)
)

(define-private (has-required-pieces (player principal) (game-type (string-ascii 32)))
    (>= (default-to u0 (map-get? player-piece-count player)) u1)
)

(define-read-only (can-play-game (player principal) (game-type (string-ascii 32)))
    (has-required-pieces player game-type)
)

(define-read-only (validate-piece-ownership (player principal) (piece-ids (list 10 uint)))
    (ok (fold check-piece-ownership piece-ids {player: player, valid: true}))
)

(define-private (check-piece-ownership (piece-id uint) (acc {player: principal, valid: bool}))
    (if (get valid acc)
        (merge acc {valid: (is-eq (some (get player acc)) (nft-get-owner? game-piece piece-id))})
        acc
    )
)


(define-map piece-rarity uint uint)
(define-map player-achievements principal {
    rare-pieces-minted: uint,
    legendary-pieces-minted: uint,
    sessions-created: uint,
    sessions-joined: uint,
    total-pieces-owned: uint
})

(define-public (mint-rare-piece (piece-type (string-ascii 32)) (color (string-ascii 16)) (game-type (string-ascii 32)) (rarity uint))
    (let ((piece-id (var-get next-piece-id))
          (current-achievements (default-to {rare-pieces-minted: u0, legendary-pieces-minted: u0, sessions-created: u0, sessions-joined: u0, total-pieces-owned: u0} 
                                   (map-get? player-achievements tx-sender))))
        (asserts! (>= (len piece-type) u1) ERR_INVALID_PIECE_TYPE)
        (asserts! (or (is-eq rarity RARITY_COMMON) (or (is-eq rarity RARITY_RARE) (is-eq rarity RARITY_LEGENDARY))) ERR_INVALID_RARITY)
        
        (try! (nft-mint? game-piece piece-id tx-sender))
        
        (map-set piece-metadata piece-id {
            piece-type: piece-type,
            color: color,
            game-type: game-type,
            created-at: stacks-block-height
        })
        
        (map-set piece-rarity piece-id rarity)
        
        (if (is-eq rarity RARITY_LEGENDARY)
            (begin
                (var-set legendary-piece-count (+ (var-get legendary-piece-count) u1))
                (map-set player-achievements tx-sender (merge current-achievements {legendary-pieces-minted: (+ (get legendary-pieces-minted current-achievements) u1)})))
            (if (is-eq rarity RARITY_RARE)
                (begin
                    (var-set rare-piece-count (+ (var-get rare-piece-count) u1))
                    (map-set player-achievements tx-sender (merge current-achievements {rare-pieces-minted: (+ (get rare-pieces-minted current-achievements) u1)})))
                true))
                
        (var-set next-piece-id (+ piece-id u1))
        (map-set player-piece-count tx-sender 
            (+ (default-to u0 (map-get? player-piece-count tx-sender)) u1))
        
        (map-set player-achievements tx-sender 
            (merge current-achievements {total-pieces-owned: (+ (get total-pieces-owned current-achievements) u1)}))
            
        (ok piece-id)))

(define-public (update-session-achievement (session-type (string-ascii 16)))
    (let ((current-achievements (default-to {rare-pieces-minted: u0, legendary-pieces-minted: u0, sessions-created: u0, sessions-joined: u0, total-pieces-owned: u0} 
                               (map-get? player-achievements tx-sender))))
        (if (is-eq session-type "created")
            (map-set player-achievements tx-sender (merge current-achievements {sessions-created: (+ (get sessions-created current-achievements) u1)}))
            (map-set player-achievements tx-sender (merge current-achievements {sessions-joined: (+ (get sessions-joined current-achievements) u1)})))
        (ok true)))

(define-read-only (get-piece-rarity (piece-id uint))
    (default-to RARITY_COMMON (map-get? piece-rarity piece-id)))

(define-read-only (get-player-achievements (player principal))
    (map-get? player-achievements player))

(define-read-only (get-rarity-stats)
    {legendary-count: (var-get legendary-piece-count), rare-count: (var-get rare-piece-count)})

(define-read-only (calculate-collection-score (player principal))
    (let ((achievements (default-to {rare-pieces-minted: u0, legendary-pieces-minted: u0, sessions-created: u0, sessions-joined: u0, total-pieces-owned: u0} 
                        (map-get? player-achievements player))))
        (+ (* (get legendary-pieces-minted achievements) u100)
           (+ (* (get rare-pieces-minted achievements) u25)
              (+ (* (get sessions-created achievements) u10)
                 (+ (* (get sessions-joined achievements) u5)
                    (get total-pieces-owned achievements)))))))



(define-map piece-listings uint {
    piece-id: uint,
    seller: principal,
    price: uint,
    listed-at: uint,
    active: bool
})

(define-map piece-to-listing uint uint)
(define-data-var next-listing-id uint u1)


(define-public (list-piece-for-sale (piece-id uint) (price uint))
    (let ((listing-id (var-get next-listing-id)))
        (asserts! (is-eq (some tx-sender) (nft-get-owner? game-piece piece-id)) ERR_NOT_AUTHORIZED)
        (asserts! (is-none (map-get? piece-to-listing piece-id)) ERR_ALREADY_LISTED)
        (asserts! (> price u0) ERR_INVALID_PRICE)
        
        (map-set piece-listings listing-id {
            piece-id: piece-id,
            seller: tx-sender,
            price: price,
            listed-at: stacks-block-height,
            active: true
        })
        
        (map-set piece-to-listing piece-id listing-id)
        (var-set next-listing-id (+ listing-id u1))
        (ok listing-id)
    )
)

(define-public (cancel-listing (listing-id uint))
    (let ((listing (unwrap! (map-get? piece-listings listing-id) ERR_NOT_FOUND)))
        (asserts! (is-eq tx-sender (get seller listing)) ERR_NOT_AUTHORIZED)
        (asserts! (get active listing) ERR_NOT_FOR_SALE)
        
        (map-set piece-listings listing-id (merge listing {active: false}))
        (map-delete piece-to-listing (get piece-id listing))
        (ok true)
    )
)

(define-public (purchase-listed-piece (listing-id uint))
    (let ((listing (unwrap! (map-get? piece-listings listing-id) ERR_NOT_FOUND))
          (piece-id (get piece-id listing))
          (seller (get seller listing))
          (price (get price listing)))
        (asserts! (get active listing) ERR_NOT_FOR_SALE)
        (asserts! (is-eq (some seller) (nft-get-owner? game-piece piece-id)) ERR_NOT_FOUND)
        
        (try! (stx-transfer? price tx-sender seller))
        (try! (nft-transfer? game-piece piece-id seller tx-sender))
        
        (map-set player-piece-count seller 
            (- (default-to u0 (map-get? player-piece-count seller)) u1))
        (map-set player-piece-count tx-sender 
            (+ (default-to u0 (map-get? player-piece-count tx-sender)) u1))
        
        (map-set piece-listings listing-id (merge listing {active: false}))
        (map-delete piece-to-listing piece-id)
        (ok piece-id)
    )
)

(define-read-only (get-listing-info (listing-id uint))
    (map-get? piece-listings listing-id)
)

(define-read-only (get-piece-listing (piece-id uint))
    (match (map-get? piece-to-listing piece-id)
        listing-id (map-get? piece-listings listing-id)
        none
    )
)

(define-read-only (is-piece-listed (piece-id uint))
    (is-some (map-get? piece-to-listing piece-id))
)


(define-map rental-offers uint {
    piece-id: uint,
    owner: principal,
    rental-price: uint,
    rental-duration: uint,
    available: bool
})

(define-map active-rentals uint {
    piece-id: uint,
    owner: principal,
    renter: principal,
    rental-end-block: uint,
    rental-price-paid: uint
})

(define-map piece-to-rental uint uint)

(define-public (create-rental-offer (piece-id uint) (rental-price uint) (rental-duration uint))
    (let ((rental-id (var-get next-rental-id)))
        (asserts! (is-eq (some tx-sender) (nft-get-owner? game-piece piece-id)) ERR_NOT_RENTAL_OWNER)
        (asserts! (is-none (map-get? piece-to-rental piece-id)) ERR_ALREADY_RENTED)
        (asserts! (> rental-price u0) ERR_INVALID_PRICE)
        (asserts! (and (>= rental-duration u144) (<= rental-duration u4320)) ERR_INVALID_DURATION)
        
        (map-set rental-offers rental-id {
            piece-id: piece-id,
            owner: tx-sender,
            rental-price: rental-price,
            rental-duration: rental-duration,
            available: true
        })
        
        (map-set piece-to-rental piece-id rental-id)
        (var-set next-rental-id (+ rental-id u1))
        (ok rental-id)
    )
)

(define-public (rent-piece (rental-id uint))
    (let ((offer (unwrap! (map-get? rental-offers rental-id) ERR_NOT_FOUND))
          (piece-id (get piece-id offer))
          (owner (get owner offer))
          (rental-price (get rental-price offer))
          (rental-duration (get rental-duration offer))
          (rental-end-block (+ stacks-block-height rental-duration)))
        (asserts! (get available offer) ERR_RENTAL_NOT_AVAILABLE)
        (asserts! (is-eq (some owner) (nft-get-owner? game-piece piece-id)) ERR_NOT_FOUND)
        
        (try! (stx-transfer? rental-price tx-sender owner))
        
        (map-set active-rentals rental-id {
            piece-id: piece-id,
            owner: owner,
            renter: tx-sender,
            rental-end-block: rental-end-block,
            rental-price-paid: rental-price
        })
        
        (map-set rental-offers rental-id (merge offer {available: false}))
        (ok rental-end-block)
    )
)

(define-public (return-rented-piece (rental-id uint))
    (let ((rental (unwrap! (map-get? active-rentals rental-id) ERR_NOT_FOUND)))
        (asserts! (>= stacks-block-height (get rental-end-block rental)) ERR_RENTAL_NOT_EXPIRED)
        
        (map-delete active-rentals rental-id)
        (map-delete piece-to-rental (get piece-id rental))
        (ok true)
    )
)

(define-read-only (get-rental-offer (rental-id uint))
    (map-get? rental-offers rental-id)
)

(define-read-only (get-active-rental (rental-id uint))
    (map-get? active-rentals rental-id)
)

(define-read-only (is-piece-rented (piece-id uint))
    (match (map-get? piece-to-rental piece-id)
        rental-id (match (map-get? active-rentals rental-id)
            rental (< stacks-block-height (get rental-end-block rental))
            false)
        false
    )
)