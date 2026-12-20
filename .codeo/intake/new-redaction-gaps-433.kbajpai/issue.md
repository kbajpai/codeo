# Issue (draft) — issue

| | |
|---|---|
| Draft | `new-redaction-gaps-433.kbajpai` |
| Updated | 2026-12-20 |

## Where this stands

Drafted from /codeo:triage run 2026-12-20, Q1. Waiting for approval at the review gate.

## Questions

None. The scope came from the triage answer ("recommended"): of the nine #433 findings in the run, F13, F17 and F18 were fixed in rounds 4 and 5, F22 is the accepted trade-off, so five remain. Proposed type: none (the repository has no Issue Types). Proposed labels: `bug`, `priority: low` (rubric line: polish or a follow-up nobody is waiting on).

## Outcome

Draft body:

    ### Description
    
    Close the redaction gaps that `/codeo:qc` recorded as non-blocking in #433 and left unfiled: five credential shapes that `redact_credentials` in `scripts/review.sh` still lets through or mis-describes in the exit-14 log.
    
    ### Motivation / Context
    
    #433 widened the exit-14 log's redaction to the generic credential forms. Its `qc.md` (rounds 3 to 5) on `main` lists the findings below, each reproduced and each classified non-blocking because it behaves as the base did or sits outside the issue's six forms. The finding ids are those of `.codeo/done/433/qc.md`. Check each against `main` before changing it. F13, F17 and F18 of the same file were fixed in rounds 4 and 5 and are not part of this issue.
    
    - **F19.** A quoted value with a one- or two-letter prefix leaks past its opening quote: `{'password': b'LEAK1'}` becomes `{'password': <redacted>'LEAK1'}`, and the same for `password=u"LEAK2"` and `password=$'LEAK3'`. Python bytes reprs and bash `$'…'` values are realistic in tool stderr.
    - **F20.** A URL parameter after a JSON-escaped or HTML-escaped `&` is not redacted: `…?state=1\u0026code=LEAK4`, `…?state=1&amp;code=LEAK5` and `%26code=LEAK6` are unchanged (when `code` is the first parameter the escaped form is over-redacted instead, the safe side).
    - **F15.** A JSON `"access_token":"SECRETVAL12345678"` of under 20 characters is not redacted, because the older `token` rule has a 20-character floor; `docs/review-engine.md` names `access_token` for URL queries only.
    - **F14.** Text escaped more than once leaks a fragment (`{\\\"password\\\":\\\"SECRETVAL\\\"}` is unchanged). The docs now say "one level of JSON escaping"; the open question is whether to cover more levels or keep the documented limit.
    - **F21.** The code comment above `redact_credentials` and the exit-14 paragraph in `docs/review-engine.md` say an unquoted value ends "at a space, quote or `&`", but a tab does not end it (`password=LEAK6<TAB>next word` becomes `password=<redacted> word`). This is on the safe side; only the sentence is imprecise.
    
    ### Key Requirements
    
    - A credential in the shapes F19, F20 and F15 describes does not reach the exit-14 log, or the docs name the shape as a documented limit.
    - Whatever the code does for F14 and F21 is what `docs/review-engine.md` and the code comment say.
    - Redaction stays on the safe side: no change leaves a credential unredacted that is redacted today.
    
    ### Acceptance Criteria
    - [ ] `{'password': b'LEAK1'}`, `password=u"LEAK2"` and `password=$'LEAK3'` are redacted through their closing quote, with a failing-first row in `tests/review.test.sh` (F19).
    - [ ] A URL parameter after `\u0026`, `&amp;` or `%26` is redacted, or `docs/review-engine.md` lists each as not covered (F20), with a test for each.
    - [ ] A JSON `access_token` value shorter than 20 characters is redacted, or the docs say it is not (F15), with a test.
    - [ ] `docs/review-engine.md` and the comment above `redact_credentials` say what the code does for a doubly escaped value (F14) and for a tab inside an unquoted value (F21).
    - [ ] Every row of the existing redaction tests still passes, and `bash tests/run.sh` passes apart from the known container-only `review.test.sh` rm-guard case.
    
    ### Out of Scope
    
    - F22 of #433: prose over-redacted into a misleading line (`password: incorrect` becomes `password: <redacted>`, codified by `tests/track.test.sh`). The issue asks for redaction on the safe side, so this is the accepted trade-off.
    - #434 (BSD-sed safe HOME escape in `review.sh`), a different defect in the same file.
    - Redaction in `codeo-track.sh` (#371 and #387, closed).
    
    ### Reference
    
    - Surfaced by `/codeo:triage` run 2026-12-20, question Q1; findings in `.codeo/done/433/qc.md` rounds 3 to 5 and `.codeo/done/433/implement.md` ("Known limits left").
    - Code: `scripts/review.sh` `redact_credentials`; docs: `docs/review-engine.md` ("The exit-14 line and its log").
