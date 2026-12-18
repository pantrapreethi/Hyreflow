# **Recruiting Ai company analysis, Automation, Powerbi Dashboards**
## What is the company about?

The company builds a recruiting platform that helps recruiters fill gaps in candidate profiles. For example, a recruiter might have a candidate’s name and employer but need a work email and phone number. The platform sends an enrichment request to external data providers and returns the details it finds.

Each customer account is a workspace. Several recruiters can share one workspace, so the analysis counts customers by workspace_id and individual users by user_id. Candidates are the people recruiters search for.

Paid customers pay a monthly or annual subscription plus usage credits. The price per credit depends on the plan. Customers who use their own provider keys do not spend platform credits. The company buys a monthly call quota from each of six providers. Every call made with the company’s keys that returns HTTP 200 uses quota, even when the provider finds nothing.
What this repository analyzes
This project uses PostgreSQL and Power BI to answer seven business questions about enrichment speed, provider capacity, customer profitability, growth, candidate data quality, marketing performance and recurring revenue. The raw/ directory contains 340,608 records across 106 files, representing 16 datasets. The provider call logs form one dataset split across 91 daily files.
## Technologies used

**VS Code**	-Wrote and organized Python scripts, SQL queries and project files.

**Docker**	-Set up and ran PostgreSQL in an isolated environment.

**PostgreSQL**	-Stored raw data, cleaned datasets and created analytical views.

**Python**	-Profiled raw files, automated data ingestion and database builds.

**SQL**	-Cleaned data, resolved duplicate identities, validated records and calculated business metrics.

**Power BI Service**	-Built interactive dashboards to answer the seven business questions.

**Git and GitHub**	-Managed version control, tracked changes and maintained the project repository.

## Data cleaning and Rows effected

CRM Contacts
- Standardized missing values and removed extra spaces in 625 records.
- Corrected 61 records where first and last names were stored together.
- Converted 97 email addresses to lowercase.
- Standardized 572 phone numbers by removing unnecessary characters.
- Removed 31 duplicate contacts after merging available information and retaining the most recently updated records.
- Expanded abbreviated job titles in 332 records.
- Standardized inconsistent city names in 403 records.
- File: sql/intermediate/crm_contacts_clean.sql

Provider Calls
- Removed 2,159 duplicate JSON records.
- Handled schema changes across 119,233 records by mapping different JSON field names into a common structure.
- Converted provider costs from cents to USD wherever applicable.
- File: sql/intermediate/provider_calls_clean.sql
  
Enrichment Runs
- Corrected 117 records where the processing start time was earlier than the request creation time.
- Standardized inconsistent status values in 1,378 records.
- File: sql/intermediate/enrich_run_clean.sql
  
Marketing Data
- Converted advertising expenditure from AED to USD in 122 records.
- Standardized inconsistent marketing source names in 41 records.
- Files: sql/intermediate/ad_spend_clean.sql, sql/intermediate/signup_attribution_clean.sql
  
Vendor People
- Standardized 2,022 LinkedIn profile URLs.
- Expanded abbreviated job titles in 636 records.
- Standardized location names in 746 records.
- File: sql/intermediate/vendor_people_clean.sql
  
Scraped Profiles
- Standardized 1,542 LinkedIn profile URLs.
- Expanded abbreviated job titles in 438 records.
- Standardized location names in 905 records.
- File: sql/intermediate/scraped_profiles_clean.sql
  
Identity Resolution
- The original dataset contained 4,966 people records across CRM, vendor and scraped profiles.
- The final dataset contains 3,000 unique people, of whom 1,496 appear across multiple sources.
- All 4,966 original records were successfully mapped to their respective person IDs using analytics.person_source_map, ensuring traceability back to the original sources.
- File: sql/analytics/identity_resolution.sql

## Command

Use **python build.py** to run the whole system. It runs raw, intermediate(cleaned datasets), analytics(datasets used to create dashboards)

*Remember it does not refresh dashboards as I used Powerbi Service and I manually uploaded the csv files into it.*

## Business question answered via dashboards

1. Enrichment Performance Dashboard
Business question: Customers say enrichment is slow. Is it?

KPIs calculated
- Average customer waiting time – Total time between submitting a request and receiving the result.
- Average queue time – Time a request waits before processing begins.
- Average execution time – Time spent processing an enrichment request.
- Average provider latency – Time taken by external providers to respond.
- Total retries and requeues – Number of additional processing attempts and requests returned to the queue.
- Unfinished requests – Requests without a completion timestamp.
The dashboard compares monthly performance across providers to help identify potential bottlenecks affecting customer experience.

SQL file: sql/analytics/provider_performance.sql

2. Provider Quota Dashboard
Business question: Who is eating our provider quota, and are we going to run out?

KPIs calculated
- Monthly quota – Number of API calls purchased from each provider.
- Customer calls – Monthly calls consumed by each workspace.
- Average daily customer consumption – Average number of calls consumed by each customer per day.
- Estimated days from reset – Number of days the next month's quota is expected to last.
- Exhaustion risk – Identifies providers likely to run out of quota before the next reset.
- Workspace id- To identify which customer uses more.
- 
SQL file: sql/analytics/workspace_quota.sql

3. Customer Profitability Dashboard
Business question: Are we losing money on any customers?

KPIs calculated
- Subscription revenue – Subscription fees earned during the reporting month.
- Credit revenue – Revenue generated from enrichment credits after accounting for refunds.
- Total revenue – Combined subscription and credit revenue.
- Provider cost – Total amount spent on provider calls for each workspace.
- Gross profit – Total revenue minus provider costs.
- Gross margin percentage – Percentage of revenue remaining after provider costs.
- Profitability status – Classifies customers as profitable, loss-making or break-even, with incomplete records flagged for review.

SQL file: sql/analytics/customer_profitability.sql

4. Investor Growth Dashboard
Business question: Are we growing? I need something for investors.

KPIs calculated
- Monthly Recurring Revenue (MRR) – Monthly subscription revenue from active paid subscriptions.
- Month-over-month MRR growth – Percentage change in recurring revenue compared with the previous month.
- Active paying customers – Number of workspaces with active paid subscriptions at the end of each month.
- Gross margin percentage – Total gross profit divided by total revenue, expressed as a percentage.
  
SQL file: sql/analytics/investor_growth.sql

5. Identity Resolution and Source Quality Dashboard
Business question: Our three people sources overlap. How many unique people do we actually have, and which source should we trust for what?

KPIs calculated
- Total unique people – Number of individuals remaining after identity resolution.
- Unique people per source – Distinct individuals available in each source.
- Email completeness – Percentage of records containing an email address.
- Phone completeness – Percentage of records containing a phone number.
- LinkedIn completeness – Percentage of records containing a LinkedIn profile.
- Company completeness – Percentage of records containing company information.
- Title completeness – Percentage of records containing job titles.
- Location completeness – Percentage of records containing location information.
The identity resolution process reduced 4,966 original records to 3,000 unique people while preserving the mapping of every original record.

The dashboard helps determine which source to prioritize for each field based on availability. Completeness alone cannot establish whether the information is accurate.

SQL files: sql/analytics/identity_resolution.sql, sql/analytics/source_quality.sql

6. Marketing Channel Performance Dashboard
Business question: Which channels bring us customers who actually pay, and what does each one cost us?

This dashboard evaluates marketing channel performance by connecting signup attribution, customer payments and advertising expenditure.

I used first-touch attribution to identify the original marketing channel through which each customer discovered the platform.

KPIs calculated
- Total signups – Number of distinct workspaces acquired through each marketing channel.
- Paying customers – Number of distinct workspaces with at least one successful payment of a positive amount.
- Total advertising spend – Total marketing expenditure per channel, converted to USD.
- Conversion rate – Percentage of signups that became paying customers.
The dashboard compares advertising expenditure with customer conversions to identify channels that bring paying customers.

Additional metric recommended: Customer acquisition cost, calculated by dividing advertising spend by paying customers, would directly answer how much each paying customer costs to acquire.

SQL file: sql/analytics/channel_summary.sql

7. MRR and Revenue Leakage Dashboard
Business question: What's our MRR, how is it moving, and where are we leaking revenue?

KPIs calculated
- Monthly Recurring Revenue (MRR) – Recurring revenue from active subscriptions at the end of each month.
- Cancellation MRR – Monthly recurring revenue lost through cancelled subscriptions.
- Refunded amount – Total invoice amounts associated with refunds.
- Failed payments – Total invoice amounts associated with unsuccessful payments.
Annual subscription prices were divided by 12 to calculate their monthly contribution. Subscription and invoice data were aggregated separately before joining to prevent double-counting.

SQL file: sql/analytics/mrr_performance.sql
