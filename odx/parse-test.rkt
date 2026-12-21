#lang racket/base

;; The ODX walker: a fixture exercising the read subset (two layers,
;; static and dynamic request params, response layouts, semantic tags)
;; plus the unread accounting and the encoding face.

(module+ test
  (require racket/list
           rackunit
           "model.rkt"
           "parse.rkt")

  (define fixture
    #<<END
<?xml version="1.0" encoding="UTF-8"?>
<ODX MODEL-VERSION="2.0.1" xmlns:odx="http://www.iso.org/22901">
  <COMPARAM-SPEC ID="CPS" SHORT-NAME="DefaultParams">
    <COMPARAMS/>
  </COMPARAM-SPEC>
  <DIAG-LAYER-CONTAINER ID="DLC1" SHORT-NAME="DoorECU">
    <BASE-VARIANTS>
      <BASE-VARIANT ID="BV1" SHORT-NAME="DoorBase">
        <DIAG-COMMS>
          <DIAG-SERVICE ID="DS1" SHORT-NAME="ReadVIN">
            <SEMANTIC>DATA-READ</SEMANTIC>
            <REQUEST-REF ID-REF="RQ1"/>
            <RESPONSE-REF ID-REF="RS1"/>
          </DIAG-SERVICE>
          <DIAG-SERVICE ID="DS2" SHORT-NAME="WriteDID">
            <SEMANTIC>DATA-WRITE</SEMANTIC>
            <REQUEST-REF ID-REF="RQ2"/>
            <RESPONSE-REF ID-REF="RS1"/>
          </DIAG-SERVICE>
        </DIAG-COMMS>
        <REQUESTS>
          <REQUEST ID="RQ1" SHORT-NAME="ReadVINReq">
            <PARAMS>
              <PARAM SEMANTIC="SERVICE-ID" BYTE-POSITION="0" BIT-LENGTH="8">
                <CODED-CONST><VALUE>22</VALUE></CODED-CONST>
              </PARAM>
              <PARAM SEMANTIC="ID" BYTE-POSITION="1" BIT-LENGTH="16">
                <CODED-CONST><VALUE>F190</VALUE></CODED-CONST>
              </PARAM>
            </PARAMS>
          </REQUEST>
          <REQUEST ID="RQ2" SHORT-NAME="WriteDIDReq">
            <PARAMS>
              <PARAM SEMANTIC="SERVICE-ID" BYTE-POSITION="0" BIT-LENGTH="8">
                <CODED-CONST><VALUE>2E</VALUE></CODED-CONST>
              </PARAM>
              <PARAM SEMANTIC="ID" BYTE-POSITION="1" BIT-LENGTH="16">
                <CODED-CONST><VALUE>F190</VALUE></CODED-CONST>
              </PARAM>
              <PARAM SEMANTIC="DATA" BYTE-POSITION="3" BIT-LENGTH="8">
                <VALUE/>
              </PARAM>
            </PARAMS>
          </REQUEST>
        </REQUESTS>
        <RESPONSES>
          <RESPONSE ID="RS1" SHORT-NAME="OK">
            <PARAMS>
              <PARAM SEMANTIC="SERVICE-ID" BYTE-POSITION="0" BIT-LENGTH="8">
                <CODED-CONST><VALUE>62</VALUE></CODED-CONST>
              </PARAM>
            </PARAMS>
          </RESPONSE>
        </RESPONSES>
      </BASE-VARIANT>
    </BASE-VARIANTS>
    <ECU-VARIANTS>
      <ECU-VARIANT ID="EV1" SHORT-NAME="DoorLeft">
        <DIAG-COMMS/>
      </ECU-VARIANT>
    </ECU-VARIANTS>
    <FUNCT-CLASSS/>
  </DIAG-LAYER-CONTAINER>
</ODX>
END
)

  (define db (read-odx-bytes (string->bytes/utf-8 fixture)))

  (test-case "the model version and layer inventory"
    (check-equal? (odx-db-odx-version db) "2.0.1")
    (check-equal? (length (odx-db-layers db)) 2)
    (check-equal? (odx-layer-kind (first (odx-db-layers db))) 'base-variant)
    (check-equal? (odx-layer-short-name (first (odx-db-layers db)))
                  "DoorBase")
    (check-equal? (odx-layer-short-name (second (odx-db-layers db)))
                  "DoorLeft"))

  (test-case "services carry refs and semantics"
    (define svc (first (odx-layer-services (first (odx-db-layers db)))))
    (check-equal? (first svc) "ReadVIN")
    (check-equal? (second svc) "RQ1")
    (check-equal? (third svc) "RS1")
    (check-equal? (fourth svc) "DATA-READ"))

  (test-case "request params sort by byte position"
    (define req
      (findf (lambda (m) (equal? (odx-message-id m) "RQ2"))
             (odx-layer-messages (first (odx-db-layers db)))))
    (check-true (and req #t))
    (define positions
      (map odx-param-byte-position (odx-message-params req)))
    (check-equal? positions '(0 1 3))
    (check-true (odx-param-dynamic?
                 (findf odx-param-dynamic? (odx-message-params req)))))

  (test-case "unread elements are counted, never silent"
    ;; COMPARAM-SPEC at top level + FUNCT-CLASSS inside the container.
    (check-true (>= (odx-db-skipped db) 2))
    (check-true (string? (odx-db-first-skipped db))))

  (test-case "the encoding face lays out static requests"
    (define-values (bytes* dynamic)
      (odx-service-request db "DoorBase" "ReadVIN"))
    (check-equal? bytes* '(#x22 #xF1 #x90))
    (check-equal? dynamic '()))

  (test-case "dynamic params answer placeholders and positions"
    (define-values (bytes* dynamic)
      (odx-service-request db "DoorBase" "WriteDID"))
    (check-equal? bytes* '(#x2E #xF1 #x90 #x00))
    (check-equal? dynamic '(3)))

  (test-case "the listing face"
    (define listing (odx-layer-services* db "DoorBase"))
    (check-equal? (length listing) 2)
    (check-equal? (hash-ref (first listing) 'name) "ReadVIN"))

  (test-case "bad input raises the argument errors"
    (check-exn exn:fail:contract?
               (lambda () (read-odx-bytes #"not xml at all <<")))
    (check-exn exn:fail:contract?
               (lambda () (read-odx-bytes #"<html/>")))
    (check-exn exn:fail:contract?
               (lambda () (odx-service-request db "Nope" "ReadVIN")))
    (check-exn exn:fail:contract?
               (lambda () (odx-service-request db "DoorBase" "Nope"))))

  (test-case "the summary face"
    (define sum (odx-db-summary db))
    (check-equal? (hash-ref sum 'version) "2.0.1")
    (check-equal? (hash-ref sum 'layers) 2)
    (check-equal? (hash-ref sum 'services) 2)))
