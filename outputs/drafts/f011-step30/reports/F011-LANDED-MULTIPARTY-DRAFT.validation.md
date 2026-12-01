# F011 DOCX validation: F011-LANDED-MULTIPARTY-DRAFT.docx

**SYNTHETIC DEVELOPMENT DRAFT - NOT AN APPROVED LEGAL INSTRUMENT.** Not legal advice; not reviewed by a lawyer.

Fixture: 05-landed-multiple-parties-zero-tax-hold.json; occupancy vacant; parties {'vendors': 2, 'purchasers': 2}; omitted conditional clauses []; modelled last clause 26

| ID | Result | Check | Detail |
|---|---|---|---|
| PKG-01 | PASS | zip container integrity (testzip) | first bad entry: None |
| PKG-02 | PASS | required package parts present | missing: [] |
| PKG-03 | PASS | every XML part is well-formed |  |
| PKG-04 | PASS | document relationships resolve to package parts | unresolved: [] |
| PKG-05 | PASS | header and footer parts declared in content types | headers=['word/header1.xml'] footers=['word/footer1.xml'] |
| PKG-06 | PASS | document title set to the F011 title | title=F011 Option for Property under Development |
| PRIV-01 | PASS | no personal names (from the source metadata) or e-mail addresses in any package part | parts with a personal needle: [] |
| PRIV-02 | PASS | creator and lastModifiedBy are the neutral renderer name | creator=jusriAI F011 renderer; lastModifiedBy=jusriAI F011 renderer |
| PAGE-01 | PASS | A4 page size, margins and header/footer distances equal the original | output=['11907', '16840', '1440', '1440', '1440', '1440', '720', '720'] source=['11907', '16840', '1440', '1440', '1440', '1440', '720', '720'] |
| PAGE-02 | PASS | exactly one section, as in the source |  |
| HDR-01 | PASS | header carries a real PAGE field (begin, instrText, separate, end) | instrText=['PAGE'] fldChar=['begin', 'separate', 'end'] |
| HDR-02 | PASS | draft label present in header | 1SYNTHETIC DEVELOPMENT DRAFT - NOT AN APPROVED LEGAL INSTRUMENT |
| FTR-01 | PASS | footer text identical to the original footer | output='F011 Option for Property under Development ' source='F011 Option for Property under Development ' |
| LEG-01 | PASS | 35 token-free source paragraphs printed verbatim (tabs and whitespace normalised) | missing: [] |
| LEG-02 | PASS | obsolete '200 .' acceptance-year stub is not printed |  |
| LEG-03 | PASS | 37 unconditional literal segments from token paragraphs appear in the DOCX | missing: [] |
| LEG-04 | PASS | distinctive F011 wording and timing preserved verbatim | missing: [] |
| TOK-01 | PASS | no unresolved HotDocs token, control word, replacement character, trace id or legacy field name in printed text | hits: [] |
| EXCL-01 | PASS | no F010-only wording (MCST, valuer) | hits: [] |
| SRC-OBS-01 | INFO | source wording refers to 'this Option to Purchase' in A-03 (preserved; for lawyer review) | source paragraphs containing the phrase: 1. The document title is 'Option for Property under Development'. Not changed. |
| MON-01 | PASS | option money: words then figures (S-09 and C-08) match fixture | expected 'Eight Thousand Dollars only (8,000.00)' |
| MON-02 | PASS | sale price: words then figures (C-01) match fixture | expected 'Singapore Dollars Eight Hundred Thousand Dollars ($800,000.00)' |
| MON-03 | PASS | F011-A-04 prints the CALC-006 deposit amount (amount_payable_on_exercise) in figures | expected 32,000.00; line: 'We enclose our cheque for the balance of the Deposit amounting to $ 32,000.00 in favour of _________' |
| DATE-01 | PASS | F011-C-04 Original Agreement date and developer name match fixture | expected '15 January 2024' and 'Example Developer Pte Ltd' |
| DATE-02 | PASS | F011-C-05 fixed completion date matches fixture | 1 July 2026 |
| CASE-01 | PASS | party names printed in uppercase in recital and signature blocks |  |
| BR-01 | PASS | F011-C-10 prints exactly the branch for the occupancy | occupancy=vacant; present=['vacant'] |
| BR-03 | PASS | F011-C-25 access clause present exactly when occupancy is not no_top | occupancy=vacant; present=True |
| BR-04 | PASS | commercial GST sentence and schedule exactly when property is commercial | commercial=False |
| BR-05 | PASS | sale-price sentence prints exactly once | count=1 |
| BR-06 | PASS | nominee wording follows option.nominee_permitted | nominee_permitted=False |
| BR-07 | PASS | furniture inventory phrase follows option.furniture_included | furniture_included=False |
| BR-08 | PASS | F011-C-14 agent clause present exactly when an agent is answered | agent answered=True |
| BR-09 | PASS | agent clause prints name and rate from the matter | rate=1 name=Example Realty Partnership |
| BR-10 | PASS | agent clause prints no derived commission amount (CALC-018 gives no derivation) |  |
| BR-11 | INFO | agent commission rate format (spec says a two-digit integer, 99 pattern) | matter rate 1 printed as '1'. Spec §11/§23 says two-digit; decision needed on '02' or '2'. |
| BR-12 | PASS | F011-C-19 stakeholding clause present exactly when the amount is answered (zero counts as answered) | answered=True amount=0 |
| BR-13 | PASS | stakeholding sum printed in figures, zero included | 0.00 |
| BR-14 | PASS | F011-C-20 Residential Property Act clause exactly for landed residential property | landed=True residential=True |
| BR-15 | PASS | flat-only common-property wording in sub-items 7.2 and 7.5 exactly for flats | flat=False |
| ACC-01 | PASS | F011-A-03 singular or plural acceptance wording matches purchaser count | purchasers=2; line='We Fictional Purchaser Holdings Pte Ltd and Fictio' |
| NUM-01 | PASS | numbering: all three source definitions declared; used instances equal the scenario's lists (EARLY and LATE always, GST only for commercial); each used instance equals one source definition | declared ['EARLY', 'GST', 'LATE']; used numIds ['12', '14']; matched {'12': ['EARLY'], '14': ['LATE']}; expected use ['EARLY', 'LATE'] |
| NUM-02 | PASS | clauses C-01 to C-07 use the EARLY list (7) | found 7 |
| NUM-03 | PASS | later list level 1: six requisition and ten completion sub-items | found 16 |
| NUM-04 | PASS | later list level 0 holds C-08 to C-26 less omitted conditional clauses | expected 19 (omitted []); found 19 |
| NUM-05 | PASS | GST list has one (c) item only for commercial property | found 0 |
| NUM-06 | PASS | last clause number equals the Step 27 checkpoint count (22, 23, 23, 24, 26) | modelled last clause 26; checkpoint 26 (landed) |
| NUM-07 | PASS | modelled clause labels equal the anchors confirmed by the spec and the lawyer's review (full configuration) | 11 anchors match |
| NUM-MODEL | INFO | Word display of numbering is modelled, not rendered | Rendered numbering has not been observed in Word or LibreOffice. The modelled labels follow the spec's rule. |
| NUM-08 | PASS | sub-items are the source's sixteen level-1 items in source order (six requisitions, ten completion documents) | output 16, source 16 |
| TBL-01 | PASS | recital and execution tables: order and count follow party counts; grids equal the source | expected [(6723,), (6723,), (4361, 4678), (4361, 4678), (4361, 4252), (4361, 4252)]; found [(6723,), (6723,), (4361, 4678), (4361, 4678), (4361, 4252), (4361, 4252)] |
| TBL-02 | PASS | table grids are the source grids (twips) | source grids [(4361, 4252), (4361, 4678), (6723,)] |
| TBL-03 | INFO | vendor execution grid total versus text width | grid 9039 twips against text width 9027: the source has the same overhang |
| SIG-01 | PASS | one witness line per execution table | found 4, expected 4 |
| SIG-02 | PASS | one NRIC / Passport No. label per execution table | found 4 |
| SIG-03 | PASS | vendor individual / company branch per party (F011-X-02) | mismatch: [] |
| SIG-04 | PASS | purchaser individual / company branch per party (F011-A-07) | mismatch: [] |
| BLK-01 | PASS | witness signature blanks (23 underscores): one per execution table | found 4, expected 4 |
| BLK-02 | PASS | party signature blanks (22) plus corporate signatory blanks for company parties | found 6, expected 6 |
| BLK-03 | PASS | cheque payee blank (25) printed once | found 1 |
| BLK-04 | PASS | purchaser solicitor name (16) and address (46) blanks printed once each | found 16:1 46:1 |
| BLK-05 | PASS | execution and acceptance date lines are open blanks, with no typed day, month or year | exec='IN WITNESS  We hereunto set our hands this            day of          '; acc='Dated this            day of                                  .' |
| BLK-06 | PASS | identity-number value cells stay empty (manual); no value is typed into an NRIC / Passport No. cell | cells=4 non-empty=[] |
| ACC-02 | PASS | acceptance copy: heading once, after execution and before the subject line | heading [113], subject [114], last IN WITNESS 96 |
| ACC-03 | PASS | acceptance subject line keeps the source mixed-case 'PuRCHASE' and the uppercase address | PuRCHASE OF Property AT : 50 SYNTHETIC TERRACE SINGAPORE 000050 |
| ACC-04 | PASS | one purchaser acceptance table per purchaser | found 2 |
| ACC-05 | PASS | cheque (A-04) and solicitor (A-05) sentences present |  |
| ASM-EQ-01 | PASS | DOCX body text equals assembly text in order (whitespace and tabs ignored) | first difference: None |
| ASM-EQ-02 | PASS | table count equals assembly table count | docx 6, assembly 6 |

**Summary:** 65 PASS, 0 FAIL, 4 INFO (65 PASS/FAIL checks).

Not performed: rendered visual comparison with the original (no Word or LibreOffice available).
