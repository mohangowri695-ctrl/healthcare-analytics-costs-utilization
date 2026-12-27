use hospital_db;

-- 1.1 overall coverage gap
select 
round(sum(TOTAL_CLAIM_COST),0) as total_claims,
round(sum(PAYER_COVERAGE),0) as covered,
round(sum(TOTAL_CLAIM_COST - PAYER_COVERAGE),0) as not_covered,
round(((sum(TOTAL_CLAIM_COST - PAYER_COVERAGE)/sum(TOTAL_CLAIM_COST))*100.0),1) AS not_covered_pct,
sum(PAYER_COVERAGE = 0)  as Zero_coverage_encounters,
round(((sum(PAYER_COVERAGE=0)/count(*))*100.0),1) as zero_coverage_pct
from encounters;

-- 1.2 coverage gap by payer
SELECT p.NAME AS payer,
COUNT(*) AS encounters,
COUNT(DISTINCT e.PATIENT) AS patients,
ROUND(SUM(e.TOTAL_CLAIM_COST), 0) AS claim,
ROUND(SUM(e.PAYER_COVERAGE), 0) AS covered,
ROUND(SUM(e.TOTAL_CLAIM_COST - e.PAYER_COVERAGE), 0) AS not_covered,
ROUND(100.0 * SUM(e.PAYER_COVERAGE) / SUM(e.TOTAL_CLAIM_COST), 1) AS coverage_pct,
ROUND(100.0 * SUM(e.TOTAL_CLAIM_COST - e.PAYER_COVERAGE)/ SUM(SUM(e.TOTAL_CLAIM_COST - e.PAYER_COVERAGE)) OVER (), 1) AS share_gap_pct
FROM encounters e
JOIN payers p ON p.Id = e.PAYER
GROUP BY p.NAME
ORDER BY not_covered DESC;

-- 1.3 who has Zero Coverage : uninsured vs insured but paid nothing 
use hospital_db;
select
case when p.NAME = 'NO_INSURANCE' then 'UNINSURED' else 'Insured payer paid 0' end as group_type,
count(*) as encounters,
count(distinct(e.PATIENT)) AS patients,
round(sum(e.TOTAL_CLAIM_COST),0) AS claim
from encounters e 
join payers p 
on p.Id = e.PAYER
where e.PAYER_COVERAGE = 0 
group by group_type;

-- 1.4 coverage gap by encounter class
select 
ENCOUNTERCLASS AS encounter_class,
count(*) as encounters,
round(sum(TOTAL_CLAIM_COST),0) as claim,
round(sum(TOTAL_CLAIM_COST - PAYER_COVERAGE),0) AS not_covered,
round(((sum(PAYER_COVERAGE)/sum(TOTAL_CLAIM_COST))*100),1) AS coverage_pct,
round(((sum(TOTAL_CLAIM_COST - PAYER_COVERAGE)/sum(sum(TOTAL_CLAIM_COST - PAYER_COVERAGE))OVER())*100),1) AS share_of_gap_pct
from encounters
group by encounter_class
order by not_covered desc;

-- 1.5 coverage gap by year (2022 is a partial year: dont read it as trend)
select 
year(START) as yr,
count(*) as encounters,
round(sum(TOTAL_CLAIM_COST),0) AS claim,
round(sum(TOTAL_CLAIM_COST - PAYER_COVERAGE),0) AS not_covered,
round(((sum(PAYER_COVERAGE)/sum(TOTAL_CLAIM_COST))*100),1) as coverage_pct
from encounters
group by year(START)
order by yr;

-- 1.6 outlier sensitivity : gap without the single most expensive customer
select
round(sum(TOTAL_CLAIM_COST - PAYER_COVERAGE),0) AS not_covered_top_claim
from encounters 
where Id <> (select id from encounters order by TOTAL_CLAIM_COST desc limit 1);

-- problem 2: Cost Concentration
-- 2.1 Share of cost and of not-covered cost held by the top 10% of patients
--     (ranked separately by each measure; 10% of 974 patients = 97)

with table_1 as (
select PATIENT,
sum(TOTAL_CLAIM_COST) as cost,
sum(TOTAL_CLAIM_COST - PAYER_COVERAGE) AS gap
from encounters
group by PATIENT
),
table_2 as (
select *,
row_number() over(order by cost desc) as rn_cost,
row_number() over(order by gap desc) as rn_gap,
count(*)over() as n
from table_1
)
select max(n) as patients,
round(max(n)*0.1) as top10_patients,
round(((sum(case when rn_cost <= round(n*0.1) then cost end)/sum(cost))*100),1) as top10_share_of_cost,
round(((sum(case when rn_gap <= round(n*0.1) then gap end)/sum(gap))*100),1) as top10_share_of_not_covered
from table_2;

-- 2.2 The most 5 expensive patients

select PATIENT,
count(*) as encounters,
round(sum(TOTAL_CLAIM_COST),0) AS cost,
round(sum(TOTAL_CLAIM_COST - PAYER_COVERAGE),0) AS not_covered,
round(((sum(TOTAL_CLAIM_COST)/sum(sum(TOTAL_CLAIM_COST))over())*100),1) as share_of_total_pct
from encounters
group by PATIENT
ORDER BY cost desc
LIMIT 5;

-- 2.3 Cumulative cost curve by patient decile (rank 1 = highest-cost patients)
with table_1 as (
select PATIENT,
sum(TOTAL_CLAIM_COST) as cost
from encounters
group by 1
),
table_2 as (
select cost,
ntile(10)over(order by cost desc) as decile
from table_1
)
select decile,
count(*) as patients,
round(sum(cost),0) as cost,
round(((sum(cost)/sum(sum(cost))over())*100),1) as share_pct
from table_2
group by decile
order by decile;

-- PROBLEM 3: INPATIENT RETURNS WITHIN 30 DAYS
-- 3.1 Overlapping stays and true 30-day returns

with table_1 as (
select PATIENT,
START,STOP,
LAG(STOP)OVER(partition by PATIENT order by START ) as prev_stop
from encounters
where ENCOUNTERCLASS = 'inpatient'
)
select count(*) as inpatient_stays,
count(distinct(PATIENT)) as patients,
sum(START < prev_stop) as over_lapping_stays,
round(100.0 * sum(START >= prev_stop and datediff(START, prev_stop) <= 30) / count(*), 1) as true_30day_pct
from table_1;

-- 3.2 Patients with the most inpatient stays
select PATIENT,
count(*) as inpatient_stays
from encounters
where ENCOUNTERCLASS = 'inpatient'
group by PATIENT
order by inpatient_stays desc
limit 10;

-- PROBLEM 4: FREQUENT ER USERS
-- 4.1 Share of ER visits from patients with 3+ visits

with table_1 as (
select PATIENT,
count(*) as visits
from encounters
where ENCOUNTERCLASS = 'emergency'
group by 1
)
select count(*) as er_patients,
sum(visits >=3) as frequent_users,
round(((sum(visits>=3)/count(*))*100),1) as frequent_pct,
sum(case when visits >=3 then visits end)  as frequency_users_visits,
ROUND(100.0 * SUM(CASE WHEN visits >= 3 THEN visits END) / SUM(visits), 1) AS share_of_er_visits_pct,
max(visits) as max_visits
from table_1;

-- LINKING THE PROBLEMS: the same patients appear repeatedly
with pc as (
select PATIENT,
sum(TOTAL_CLAIM_COST) AS cost
from encounters 
group by PATIENT
),
top_cost as (
select PATIENT from (select PATIENT,row_number()over(order by cost desc) as rn from pc)x
where rn <=97
),
freq_er as (
select PATIENT 
from encounters
where ENCOUNTERCLASS = 'emergency'
group by PATIENT
having count(*) >= 3
),
inpt as (
select distinct PATIENT 
From encounters
where ENCOUNTERCLASS = 'inpatient')
SELECT
    (SELECT COUNT(*) FROM top_cost t JOIN freq_er f ON f.PATIENT = t.PATIENT) AS topcost_and_freq_er,
    (SELECT COUNT(*) FROM top_cost t JOIN inpt i    ON i.PATIENT = t.PATIENT) AS topcost_and_inpatient,
    (SELECT COUNT(*) FROM freq_er f JOIN inpt i     ON i.PATIENT = f.PATIENT) AS freq_er_and_inpatient;

















