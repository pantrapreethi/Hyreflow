CREATE OR REPLACE VIEW analytics.source_quality AS
WITH people_count AS (
    SELECT
        source,
        COUNT(DISTINCT person_id) AS people_per_source
    FROM analytics.person_source_map
    GROUP BY source
),
completeness AS (
    SELECT
        source,

        ROUND(100.0 * COUNT(COALESCE(email_1, email_2))
            / COUNT(*), 2) AS email_pct,

        ROUND(100.0 * COUNT(phone)
            / COUNT(*), 2) AS phone_pct,

        ROUND(100.0 * COUNT(linkedin_url)
            / COUNT(*), 2) AS linkedin_pct,

        ROUND(100.0 * COUNT(company)
            / COUNT(*), 2) AS company_pct,

        ROUND(100.0 * COUNT(title)
            / COUNT(*), 2) AS title_pct,

        ROUND(100.0 * COUNT(location)
            / COUNT(*), 2) AS location_pct

    FROM analytics.people_combined
    GROUP BY source
)
SELECT
    field,

    MAX(value) FILTER (WHERE c.source = 'crm') AS crm,

    MAX(value) FILTER (WHERE c.source = 'vendor') AS vendor,

    MAX(value) FILTER (WHERE c.source = 'scraped') AS scraped,

    (SELECT COUNT(*) FROM analytics.person) AS unique_people
FROM completeness c
LEFT JOIN people_count p
    ON c.source = p.source

cROSS JOIN LATERAL (
    VALUES
        ('Unique people', p.people_per_source),
        ('Email completeness', email_pct),
        ('Phone completeness', phone_pct),
        ('LinkedIn completeness', linkedin_pct),
        ('Company completeness', company_pct),
        ('Title completeness', title_pct),
        ('Location completeness', location_pct)
) AS metrics(field, value)
GROUP BY field;

select *
from analytics.source_quality, analytics.person_source_map;