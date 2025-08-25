(define-non-fungible-token game-piece uint)

(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_OWNER (err u100))
(define-constant ERR_NOT_AUTHORIZED (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_NOT_FOUND (err u103))
(define-constant ERR_SESSION_FULL (err u104))
(define-constant ERR_SESSION_NOT_ACTIVE (err u105))
(define-constant ERR_INVALID_PIECE_TYPE (err u106))

(define-data-var next-piece-id uint u1)
(define-data-var next-session-id uint u1)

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
