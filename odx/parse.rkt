#lang racket/base

;; The ODX 2.x walker — the honest subset: DIAG-LAYER-CONTAINER with
;; BASE-VARIANTS/ECU-VARIANTS, each layer's DIAG-COMMS/DIAG-SERVICE
;; entries, the REQUESTS/RESPONSES definitions with their PARAMS
;; (CODED-CONST answers its fixed byte; VALUE/RESERVED stay dynamic).
;; Everything else (COMPARAM-SPEC, DIAG-DATA-DICTIONARY-SPEC, state
;; charts, functional groups) is counted with a first sample.

(require (only-in racket/file file->bytes)
         racket/list
         racket/string
         "model.rkt"
         "reader.rkt")

(provide read-odx
         read-odx-bytes
         odx-service-request
         odx-layer-services*)

;; ---- params -----------------------------------------------------------------

(define (parse-param e)
  ;; PARAM carries SEMANTIC / BYTE-POSITION / BIT-LENGTH as XML
  ;; attributes; the fixed value rides a CODED-CONST child element's
  ;; VALUE (a hex string like "22" or "F190").
  (define name (or (xe-attr e 'SHORT-NAME)
                   (xe-attr e 'ID)
                   "?"))
  (define sem (xe-attr e 'SEMANTIC))
  (define semantic (and sem (string->symbol (string-upcase sem))))
  (define pos (let ([v (xe-attr e 'BYTE-POSITION)])
                (and v (string->number v))))
  (define len (let ([v (xe-attr e 'BIT-LENGTH)])
                (and v (string->number v))))
  (define cc (xe-find e 'CODED-CONST))
  (define coded
    (and cc
         (let ([v (xe-find cc 'VALUE)])
           (and v (string->number (string-trim (xe-text v)) 16)))))
  (odx-param name semantic pos len coded (not cc)))

(define (parse-params e)
  (sort (filter values (map parse-param (xe-find* e 'PARAM)))
        < #:key odx-param-byte-position))

;; ---- messages (REQUEST / RESPONSE) --------------------------------------------

(define (parse-message e)
  (odx-message (xe-attr e 'ID)
               (or (xe-attr e 'SHORT-NAME) (xe-attr e 'ID) "?")
               (let ([ps (xe-find e 'PARAMS)])
                 (if ps (parse-params ps) '()))))

;; ---- layers -------------------------------------------------------------------

(define (parse-layer e kind)
  (define comms (xe-find e 'DIAG-COMMS))
  (define services
    (if (not comms)
        '()
        (for/list ([svc (in-list (xe-find* comms 'DIAG-SERVICE))])
          (define req-ref (xe-find svc 'REQUEST-REF))
          (define res-ref (xe-find svc 'RESPONSE-REF))
          (define sem (xe-find svc 'SEMANTIC))
          (list (or (xe-attr svc 'SHORT-NAME) (xe-attr svc 'ID) "?")
                (and req-ref (xe-attr req-ref 'ID-REF))
                (and res-ref (xe-attr res-ref 'ID-REF))
                (and sem (string-upcase (xe-text sem)))))))
  (define (messages-of container-name element-name)
    (define c (xe-find e container-name))
    (if (not c)
        '()
        (for/list ([r (in-list (xe-find* c element-name))])
          (parse-message r))))
  (define messages
    (append (messages-of 'REQUESTS 'REQUEST)
            (messages-of 'RESPONSES 'RESPONSE)))
  (odx-layer (xe-attr e 'ID)
             (or (xe-attr e 'SHORT-NAME) (xe-attr e 'ID) "?")
             kind
             services
             messages))

;; ---- the file walker ------------------------------------------------------------

;; The top-level element names this reader understands; anything else
;; at the top level counts as unread with a first sample.
(define known-top
  '(DIAG-LAYER-CONTAINER COMPARAM-SPEC DIAG-LAYER-CONTAINER))

(define (read-odx path)
  (read-odx-bytes (file->bytes path)))

(define (read-odx-bytes raw)
  (define root (xml->xexpr* raw))
  (unless root
    (raise-argument-error 'read-odx-bytes "readable ODX XML" "…"))
  (unless (eq? (xe-name root) 'ODX)
    (raise-argument-error 'read-odx-bytes
                          "an ODX document (root element ODX)"
                          (symbol->string (xe-name root))))
  (define version (or (xe-attr root 'MODEL-VERSION)
                      (xe-attr root 'VERSION)
                      "2.x"))
  (define layers '())
  (define skipped 0)
  (define first-skipped #f)
  (for ([e (in-list (xe-children root))])
    (cond
      [(eq? (xe-name e) 'DIAG-LAYER-CONTAINER)
       (for ([group (in-list (xe-children e))])
         (cond
           [(eq? (xe-name group) 'BASE-VARIANTS)
            (set! layers
                  (append layers
                          (for/list ([v (in-list (xe-find* group 'BASE-VARIANT))])
                            (parse-layer v 'base-variant))))]
           [(eq? (xe-name group) 'ECU-VARIANTS)
            (set! layers
                  (append layers
                          (for/list ([v (in-list (xe-find* group 'ECU-VARIANT))])
                            (parse-layer v 'ecu-variant))))]
           [else
            (set! skipped (add1 skipped))
            (unless first-skipped
              (set! first-skipped
                    (format "~a inside ~a"
                            (xe-name group)
                            (or (xe-attr e 'SHORT-NAME) "container"))))]))]
      [else
       (set! skipped (add1 skipped))
       (unless first-skipped
         (set! first-skipped (symbol->string (xe-name e))))]))
  (odx-db version layers skipped first-skipped))

;; ---- the encoding face -------------------------------------------------------------

;; The static request bytes for a service: coded-const params laid out
;; at their byte positions; dynamic params answer 0x00 placeholders
;; (the console edits them). Answers (values bytes dynamic-positions):
;; dynamic-positions lists the byte indexes the caller should fill.
(define (odx-service-request db layer-name service-name)
  (define layer
    (findf (lambda (l) (equal? (odx-layer-short-name l) layer-name))
           (odx-db-layers db)))
  (unless layer
    (raise-argument-error 'odx-service-request
                          "a layer short name in the database"
                          layer-name))
  (define svc (findf (lambda (s) (equal? (first s) service-name))
                     (odx-layer-services layer)))
  (unless svc
    (raise-argument-error 'odx-service-request
                          "a service of that layer"
                          service-name))
  (define req-id (second svc))
  (unless req-id
    (raise-argument-error 'odx-service-request
                          "a service with a request" service-name))
  (define msg (findf (lambda (m) (equal? (odx-message-id m) req-id))
                     (odx-layer-messages layer)))
  (unless msg
    (raise-argument-error 'odx-service-request
                          "a request defined in that layer" req-id))
  (define params (odx-message-params msg))
  ;; A param spans ceil(bit-length/8) bytes from its position; a coded
  ;; constant lays out big-endian across them, dynamic params mark
  ;; every spanned byte.
  (define (span p)
    (+ (or (odx-param-byte-position p) 0)
       (max 1 (quotient (+ (or (odx-param-bit-length p) 8) 7) 8))))
  (define size
    (if (null? params) 0 (apply max (map span params))))
  (define buf (make-vector (max 0 size) #f))
  (define dynamic '())
  (for ([p (in-list params)])
    (define pos (or (odx-param-byte-position p) 0))
    (define nbytes (max 1 (quotient (+ (or (odx-param-bit-length p) 8) 7) 8)))
    (if (odx-param-dynamic? p)
        (for ([i (in-range pos (+ pos nbytes))])
          (set! dynamic (cons i dynamic)))
        (let ([v (or (odx-param-coded-value p) 0)])
          (for ([i (in-range nbytes)])
            (vector-set! buf (+ pos i)
                         (bitwise-and
                          #xFF
                          (arithmetic-shift
                           v (- (* 8 (- nbytes 1 i))))))))))
  (values
   (for/list ([i (in-range size)])
     (define v (vector-ref buf i))
     (if (integer? v) (bitwise-and #xFF v) #x00))
   (reverse dynamic)))

;; The named-service listing for UIs and agents.
(define (odx-layer-services* db layer-name)
  (define layer
    (findf (lambda (l) (equal? (odx-layer-short-name l) layer-name))
           (odx-db-layers db)))
  (and layer
       (for/list ([s (in-list (odx-layer-services layer))])
         (hasheq 'name (first s)
                 'request (second s)
                 'response (third s)
                 'semantic (fourth s)))))
