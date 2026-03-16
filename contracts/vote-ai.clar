;; VoteAI - AI-Driven Voting Forecasts Smart Contract
;; This contract manages AI-powered predictions for referendum outcomes,
;; tracks predictor reputation, and distributes rewards based on accuracy.

;; ========================================
;; CONSTANTS
;; ========================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u401))
(define-constant ERR-INVALID-PARAMS (err u402))
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-ALREADY-EXISTS (err u409))
(define-constant ERR-REFERENDUM-CLOSED (err u410))
(define-constant ERR-REFERENDUM-ACTIVE (err u411))
(define-constant ERR-ALREADY-VOTED (err u412))
(define-constant ERR-INSUFFICIENT-BALANCE (err u413))
(define-constant ERR-INVALID-CONFIDENCE (err u414))
(define-constant ERR-DEADLINE-PASSED (err u415))

;; Contract configuration
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MIN-CONFIDENCE-SCORE u1)
(define-constant MAX-CONFIDENCE-SCORE u100)
(define-constant PREDICTION-REWARD u1000)
(define-constant VOTING-REWARD u100)
(define-constant REPUTATION-MULTIPLIER u10)

;; ========================================
;; DATA VARIABLES
;; ========================================

;; Global counters
(define-data-var referendum-counter uint u0)
(define-data-var prediction-counter uint u0)
(define-data-var vote-counter uint u0)

;; Contract settings
(define-data-var contract-active bool true)
(define-data-var total-rewards-distributed uint u0)

;; ========================================
;; DATA MAPS
;; ========================================

;; Referendum data structure
(define-map referendums uint {
    creator: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    created-at: uint,
    voting-deadline: uint,
    outcome-deadline: uint,
    status: (string-ascii 20), ;; "active", "voting-closed", "finalized"
    actual-outcome: (optional (string-ascii 50)),
    total-predictions: uint,
    total-votes: uint
})

;; Prediction data structure
(define-map predictions uint {
    referendum-id: uint,
    predictor: principal,
    confidence-score: uint, ;; 1-100
    predicted-outcome: (string-ascii 50),
    model-description: (string-ascii 300),
    created-at: uint,
    accuracy-score: (optional uint), ;; Calculated after outcome
    votes-received: uint,
    positive-votes: uint
})

;; Predictor reputation and statistics
(define-map predictors principal {
    total-predictions: uint,
    correct-predictions: uint,
    average-confidence: uint,
    reputation-score: uint,
    total-rewards-earned: uint,
    last-activity: uint
})

;; Votes on prediction accuracy
(define-map prediction-votes uint {
    prediction-id: uint,
    voter: principal,
    is-accurate: bool,
    comment: (string-ascii 200),
    created-at: uint
})

;; Track user votes to prevent double voting
(define-map user-prediction-votes {user: principal, prediction-id: uint} bool)

;; Reward tracking
(define-map user-rewards principal uint)

;; ========================================
;; PRIVATE FUNCTIONS
;; ========================================

;; Validate referendum parameters
(define-private (validate-referendum-params (title (string-ascii 100)) 
                                          (description (string-ascii 500))
                                          (voting-deadline uint)
                                          (outcome-deadline uint))
    (and 
        (> (len title) u0)
        (> (len description) u0)
        (> voting-deadline stacks-block-height)
        (> outcome-deadline voting-deadline)
        (<= (- outcome-deadline voting-deadline) u10000) ;; Max 10000 blocks between deadlines
    )
)

;; Calculate accuracy score based on confidence and correctness
(define-private (calculate-accuracy-score (confidence uint) (is-correct bool))
    (if is-correct
        confidence ;; Reward confidence if correct
        (- MAX-CONFIDENCE-SCORE confidence) ;; Penalize overconfidence if wrong
    )
)

;; Update predictor reputation
(define-private (update-predictor-reputation (predictor principal) 
                                            (new-accuracy uint)
                                            (confidence uint))
    (let ((current-stats (default-to 
                            {total-predictions: u0, correct-predictions: u0, 
                             average-confidence: u0, reputation-score: u0,
                             total-rewards-earned: u0, last-activity: stacks-block-height}
                            (map-get? predictors predictor))))
        (let ((total-preds (+ (get total-predictions current-stats) u1))
              (correct-preds (+ (get correct-predictions current-stats) 
                              (if (>= new-accuracy u50) u1 u0)))
              (new-avg-confidence (/ (+ (* (get average-confidence current-stats)
                                          (get total-predictions current-stats))
                                       confidence)
                                    total-preds))
              (new-reputation (/ (* (+ correct-preds u1) u100) (+ total-preds u1))))
            (map-set predictors predictor 
                (merge current-stats {
                    total-predictions: total-preds,
                    correct-predictions: correct-preds,
                    average-confidence: new-avg-confidence,
                    reputation-score: new-reputation,
                    last-activity: stacks-block-height
                })
            )
        )
    )
)

;; Distribute rewards based on accuracy
(define-private (distribute-prediction-reward (predictor principal) (accuracy uint))
    (let ((reward-amount (/ (* PREDICTION-REWARD accuracy) u100))
          (current-rewards (default-to u0 (map-get? user-rewards predictor))))
        (map-set user-rewards predictor (+ current-rewards reward-amount))
        (var-set total-rewards-distributed 
                (+ (var-get total-rewards-distributed) reward-amount))
        (ok reward-amount)
    )
)

;; ========================================
;; PUBLIC FUNCTIONS
;; ========================================

;; Create a new referendum
(define-public (create-referendum (title (string-ascii 100))
                                 (description (string-ascii 500))
                                 (voting-deadline uint)
                                 (outcome-deadline uint))
    (let ((referendum-id (+ (var-get referendum-counter) u1)))
        (asserts! (var-get contract-active) ERR-NOT-AUTHORIZED)
        (asserts! (validate-referendum-params title description voting-deadline outcome-deadline) 
                 ERR-INVALID-PARAMS)
        
        (map-set referendums referendum-id {
            creator: tx-sender,
            title: title,
            description: description,
            created-at: stacks-block-height,
            voting-deadline: voting-deadline,
            outcome-deadline: outcome-deadline,
            status: "active",
            actual-outcome: none,
            total-predictions: u0,
            total-votes: u0
        })
        
        (var-set referendum-counter referendum-id)
        (ok referendum-id)
    )
)

;; Submit AI model prediction
(define-public (submit-prediction (referendum-id uint)
                                 (confidence-score uint)
                                 (predicted-outcome (string-ascii 50))
                                 (model-description (string-ascii 300)))
    (let ((prediction-id (+ (var-get prediction-counter) u1))
          (referendum-data (unwrap! (map-get? referendums referendum-id) ERR-NOT-FOUND)))
        
        (asserts! (var-get contract-active) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status referendum-data) "active") ERR-REFERENDUM-CLOSED)
        (asserts! (<= stacks-block-height (get voting-deadline referendum-data)) ERR-DEADLINE-PASSED)
        (asserts! (and (>= confidence-score MIN-CONFIDENCE-SCORE) 
                       (<= confidence-score MAX-CONFIDENCE-SCORE)) ERR-INVALID-CONFIDENCE)
        (asserts! (> (len predicted-outcome) u0) ERR-INVALID-PARAMS)
        (asserts! (> (len model-description) u0) ERR-INVALID-PARAMS)
        
        ;; Create prediction
        (map-set predictions prediction-id {
            referendum-id: referendum-id,
            predictor: tx-sender,
            confidence-score: confidence-score,
            predicted-outcome: predicted-outcome,
            model-description: model-description,
            created-at: stacks-block-height,
            accuracy-score: none,
            votes-received: u0,
            positive-votes: u0
        })
        
        ;; Update referendum stats
        (map-set referendums referendum-id 
            (merge referendum-data {
                total-predictions: (+ (get total-predictions referendum-data) u1)
            })
        )
        
        ;; Update predictor stats
        (let ((current-predictor (default-to 
                                   {total-predictions: u0, correct-predictions: u0,
                                    average-confidence: u0, reputation-score: u0,
                                    total-rewards-earned: u0, last-activity: stacks-block-height}
                                   (map-get? predictors tx-sender))))
            (map-set predictors tx-sender 
                (merge current-predictor {
                    last-activity: stacks-block-height
                })
            )
        )
        
        (var-set prediction-counter prediction-id)
        (ok prediction-id)
    )
)

;; Vote on prediction accuracy (community governance)
(define-public (vote-on-prediction (prediction-id uint)
                                  (is-accurate bool)
                                  (comment (string-ascii 200)))
    (let ((vote-id (+ (var-get vote-counter) u1))
          (prediction-data (unwrap! (map-get? predictions prediction-id) ERR-NOT-FOUND))
          (referendum-data (unwrap! (map-get? referendums (get referendum-id prediction-data)) ERR-NOT-FOUND)))
        
        (asserts! (var-get contract-active) ERR-NOT-AUTHORIZED)
        (asserts! (is-none (map-get? user-prediction-votes {user: tx-sender, prediction-id: prediction-id}))
                 ERR-ALREADY-VOTED)
        (asserts! (not (is-eq tx-sender (get predictor prediction-data))) ERR-NOT-AUTHORIZED)
        
        ;; Record vote
        (map-set prediction-votes vote-id {
            prediction-id: prediction-id,
            voter: tx-sender,
            is-accurate: is-accurate,
            comment: comment,
            created-at: stacks-block-height
        })
        
        ;; Mark user as voted
        (map-set user-prediction-votes {user: tx-sender, prediction-id: prediction-id} true)
        
        ;; Update prediction vote counts
        (map-set predictions prediction-id 
            (merge prediction-data {
                votes-received: (+ (get votes-received prediction-data) u1),
                positive-votes: (+ (get positive-votes prediction-data) 
                                  (if is-accurate u1 u0))
            })
        )
        
        ;; Update referendum vote count
        (map-set referendums (get referendum-id prediction-data)
            (merge referendum-data {
                total-votes: (+ (get total-votes referendum-data) u1)
            })
        )
        
        ;; Distribute voting reward
        (let ((current-rewards (default-to u0 (map-get? user-rewards tx-sender))))
            (map-set user-rewards tx-sender (+ current-rewards VOTING-REWARD))
        )
        
        (var-set vote-counter vote-id)
        (ok vote-id)
    )
)

;; Finalize referendum and calculate accuracy
(define-public (finalize-referendum (referendum-id uint) (actual-outcome (string-ascii 50)))
    (let ((referendum-data (unwrap! (map-get? referendums referendum-id) ERR-NOT-FOUND)))
        (asserts! (or (is-eq tx-sender (get creator referendum-data))
                     (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
        (asserts! (> stacks-block-height (get outcome-deadline referendum-data)) ERR-REFERENDUM-ACTIVE)
        (asserts! (is-eq (get status referendum-data) "active") ERR-REFERENDUM-CLOSED)
        (asserts! (> (len actual-outcome) u0) ERR-INVALID-PARAMS)
        
        ;; Update referendum status
        (map-set referendums referendum-id 
            (merge referendum-data {
                status: "finalized",
                actual-outcome: (some actual-outcome)
            })
        )
        
        (ok true)
    )
)

;; Calculate and distribute rewards for a specific prediction
(define-public (calculate-prediction-accuracy (prediction-id uint))
    (let ((prediction-data (unwrap! (map-get? predictions prediction-id) ERR-NOT-FOUND))
          (referendum-data (unwrap! (map-get? referendums (get referendum-id prediction-data)) ERR-NOT-FOUND)))
        
        (asserts! (is-eq (get status referendum-data) "finalized") ERR-REFERENDUM-ACTIVE)
        (asserts! (is-none (get accuracy-score prediction-data)) ERR-ALREADY-EXISTS)
        
        (let ((actual-outcome (unwrap! (get actual-outcome referendum-data) ERR-NOT-FOUND))
              (predicted-outcome (get predicted-outcome prediction-data))
              (confidence (get confidence-score prediction-data))
              (is-correct (is-eq actual-outcome predicted-outcome))
              (accuracy (calculate-accuracy-score confidence is-correct)))
            
            ;; Update prediction with accuracy score
            (map-set predictions prediction-id 
                (merge prediction-data {
                    accuracy-score: (some accuracy)
                })
            )
            
            ;; Update predictor reputation
            (update-predictor-reputation (get predictor prediction-data) accuracy confidence)
            
            ;; Distribute rewards
            (unwrap-panic (distribute-prediction-reward (get predictor prediction-data) accuracy))
            
            (ok accuracy)
        )
    )
)

;; Claim accumulated rewards
(define-public (claim-rewards)
    (let ((reward-amount (default-to u0 (map-get? user-rewards tx-sender))))
        (asserts! (> reward-amount u0) ERR-INSUFFICIENT-BALANCE)
        
        ;; Reset user rewards
        (map-set user-rewards tx-sender u0)
        
        ;; Update predictor total earnings
        (let ((predictor-data (default-to 
                                {total-predictions: u0, correct-predictions: u0,
                                 average-confidence: u0, reputation-score: u0,
                                 total-rewards-earned: u0, last-activity: stacks-block-height}
                                (map-get? predictors tx-sender))))
            (map-set predictors tx-sender 
                (merge predictor-data {
                    total-rewards-earned: (+ (get total-rewards-earned predictor-data) reward-amount)
                })
            )
        )
        
        (ok reward-amount)
    )
)

;; ========================================
;; READ-ONLY FUNCTIONS
;; ========================================

;; Get referendum details
(define-read-only (get-referendum (referendum-id uint))
    (map-get? referendums referendum-id)
)

;; Get prediction details
(define-read-only (get-prediction (prediction-id uint))
    (map-get? predictions prediction-id)
)

;; Get predictor statistics
(define-read-only (get-predictor-stats (predictor principal))
    (map-get? predictors predictor)
)

;; Get vote details
(define-read-only (get-vote (vote-id uint))
    (map-get? prediction-votes vote-id)
)

;; Get user's pending rewards
(define-read-only (get-pending-rewards (user principal))
    (default-to u0 (map-get? user-rewards user))
)

;; Check if user has voted on prediction
(define-read-only (has-voted-on-prediction (user principal) (prediction-id uint))
    (is-some (map-get? user-prediction-votes {user: user, prediction-id: prediction-id}))
)

;; Get contract statistics
(define-read-only (get-contract-stats)
    {
        total-referendums: (var-get referendum-counter),
        total-predictions: (var-get prediction-counter),
        total-votes: (var-get vote-counter),
        total-rewards-distributed: (var-get total-rewards-distributed),
        contract-active: (var-get contract-active)
    }
)

;; Get referendum status
(define-read-only (get-referendum-status (referendum-id uint))
    (match (map-get? referendums referendum-id)
        referendum-data (some (get status referendum-data))
        none
    )
)

