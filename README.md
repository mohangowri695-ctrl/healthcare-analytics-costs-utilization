# Healthcare Analytics: Understanding Healthcare Costs and Patient Utilization

An end-to-end analytics project that finds where hospital costs go, who pays for them, and which patients drive spending and repeat use. Built with **MySQL, Python, Excel and Power BI**, with business analysis documentation (BRD, stakeholder map and RACI, user stories, MoSCoW backlog and traceability matrix).

![Home page of the Power BI report](images/01_home.png)

> **Data note:** the data is synthetic (Synthea, via Maven Analytics). The hospital, stakeholders and targets are illustrative. Findings demonstrate method, not real hospital performance.

---

## Business problem

Hospital leadership struggles with **$70.4M (69%) of billed costs not being paid by insurers**, concentrated in uninsured patients and a small group of high-cost patients, alongside repeat inpatient stays and frequent emergency room use. I analyzed **27,891 encounters** to recommend coverage, care-management and ER-reduction actions, measured by share paid, cost per high-cost patient, 30-day return rate and ER visits per frequent user.

## Key findings

| # | Problem | Evidence |
|---|---|---|
| 1 | **Coverage gap** | $101.5M billed, $31.1M paid, **$70.4M not covered (69.4%)**. Uninsured patients account for 70% of the gap (8,807 encounters, 262 patients, $49.3M). Five private payers paid about 0%. Urgent care was paid only 13.1%. |
| 2 | **Cost concentration** | The **top 10% of patients (97) account for 70.3%** of billed cost ($71.3M). The top 5 patients account for $24.4M. |
| 3 | **Inpatient returns** | **438 of 1,135 inpatient stays (38.6%)** began within 30 days of the same patient's previous stay ending. 143 stays overlap the previous stay and are shown separately. |
| 4 | **ER overuse** | **135 patients (29%) with 3 or more visits account for 80.7%** of 2,322 ER visits. One patient had 200 visits. |

## Recommendations and estimated impact

| Recommendation | Estimated billed dollars covered or saved | Share of gap |
|---|---|---|
| Help uninsured patients enroll in coverage (25% enrollment, best case) | about $11.6M | 16.4% |
| Verify, then audit, five low-paying private payers | about $11.0M | 15.6% |
| Care management for the 97 highest-cost patients (10% cost reduction) | about $7.1M | 10.1% |
| Raise urgent care payment to the hospital average | about $4.1M | 5.8% |

**The scenarios overlap and must not be added together.** The 25% and 10% inputs are illustrative. Using Medicare or the hospital average instead of the Medicaid rate for enrollment gives $9.6M or $3.8M.

## Dashboard preview

| Coverage Gap | Cost Concentration |
|---|---|
| ![Coverage gap](images/03_coverage_gap.png) | ![Cost concentration](images/04_cost_concentration.png) |
| **Inpatient Returns** | **ER Utilization** |
| ![Inpatient returns](images/05_inpatient_returns.png) | ![ER utilization](images/06_er_utilization.png) |

The full 7-page report is in [`powerbi/`](powerbi/) (PDF export), with an Overview page and a Recommendations page.

## Tools and workflow

| Step | Tool | What it was used for |
|---|---|---|
| 1. Validate and clean | **Python** (pandas) | Row counts, nulls, duplicates, join keys, date logic, cost checks, data-quality log |
| 2. Analyze | **MySQL** | Coverage by payer, class and year; cost concentration with window functions; inpatient returns with `LAG()`; frequent ER users |
| 3. Cross-check | **Excel** | Power Query, PivotTables, a validation sheet (12 of 12 figures match SQL) and a what-if scenario model |
| 4. Communicate | **Power BI** | 7-page interactive report with DAX measures, navigation and recommendations on every page |

## Data quality and validation

All 12 key figures match between Excel and SQL. Problems found while validating, and how they were handled:

| Issue | Effect | Decision |
|---|---|---|
| The SQL load script dropped one patient row (973 instead of 974) | 19 encounters lost in joins | Found by reconciling with the CSV; the missing row was inserted |
| Excel rounded `Not_Covered` to whole numbers | Totals about 0.004% too high | Changed the column to Decimal Number |
| Power Query converted UTC timestamps to local time | Year counts off by 1 to 4 (3,883 vs 3,885 for 2014) | Year taken from the original text |
| 2022 is a partial year (220 encounters) | Would look like a collapse in trends | Excluded from trends and labelled |
| 60% of procedures fall outside their encounter window | Time-based joins unreliable | Procedures joined by encounter ID only |
| 89 zero-cost claims; 53 encounters after the death date | Mostly death certifications and hospice admissions | Kept, excluded from average cost, flagged |
| One $641,883 emergency claim with no coverage | About 0.9% of the unpaid total | Results checked with and without it |

## Excel validation and scenarios

| Validation (12 of 12 match SQL) | Scenario model |
|---|---|
| ![Validation](excel/excel_validation.png) | ![Scenario model](excel/excel_scenarios_01.png) |

More: [scenario assumptions](excel/excel_scenarios_02.png) | [KPI sheet](excel/excel_kpi_sheet.png) | [pivot by payer](excel/excel_pivot_payer.png) | [pivot by class](excel/excel_pivot_class.png) | [pivot by year](excel/excel_pivot_year.png)

## Definitions

- **Not covered** = billed cost minus the amount paid by the payer (it may be paid by the patient or written off; the data cannot show which).
- **30-day return** = an inpatient stay starting within 30 calendar days of the same patient's previous inpatient stay ending. Overlapping stays are counted separately.
- **Frequent ER user** = a patient with 3 or more emergency encounters.
- **High-cost patient** = a patient in the top 10% by total billed cost (97 patients).

## Repository structure

```
healthcare-analytics/
├── README.md
├── data/                  How to get the dataset (no data files are included)
├── sql/                   hospital_analysis.sql and exported results
├── python/                01_data_validation.ipynb
├── excel/                 Screenshots of pivots, validation and scenarios
├── powerbi/               Dashboard PDF export and page screenshots
├── docs/                  Case study and business analysis documentation (PDF)
└── images/                Screenshots used in this README
```

## Business analysis documentation

The [`docs/`](docs/) folder contains the **case study** and the **business analysis documentation**: Business Requirements Document, stakeholder map and RACI matrix, eight user stories with Given-When-Then acceptance criteria, MoSCoW backlog and a requirements traceability matrix.

## How to reproduce

1. Download the **Hospital Patient Records** dataset from the [Maven Analytics Data Playground](https://mavenanalytics.io/data-playground) (see `data/README.md`).
2. Run the dataset's SQL script in MySQL to create `hospital_db`, then check the row counts: 10 payers, **974 patients**, 27,891 encounters, 47,701 procedures. The supplied script omits the last patient row, so insert it from `patients.csv` if your patient count is 973.
3. Run `sql/hospital_analysis.sql` one query at a time and compare with the exported results.
4. Open `python/01_data_validation.ipynb`, set `DATA_DIR` to your CSV folder and run all cells.
5. Rebuild the Excel pivots and the Power BI model from the CSV files (set dates as text so no time-zone shift occurs).

## Limitations

- Synthetic data; findings demonstrate method, not real hospital performance.
- Amounts are billed, not collected. Scenario inputs are assumptions, and program costs are not modeled (results are gross benefit).
- The near-zero payments from five private payers may be an artifact of the synthetic data and should be verified before any action.
- 2022 is a partial year; patient groups with very high cost or use drive many results.

## Data source and citation

Hospital Patient Records, Maven Analytics Data Playground. Generated with Synthea: Walonoski J. et al., *Synthea: An approach, method, and software mechanism for generating synthetic patients and the synthetic electronic health care record*, JAMIA, 2018.

## Author

Mohana Prasath G | Aspiring Data / Business Analyst
www.linkedin.com/in/mohana-prasath-g-| mohangowri695@gmail.com
