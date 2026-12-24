# Statistical methods and findings

All results describe synthetic data. Known effects were built in so the methods could be checked.

| Question | Method | Finding |
|---|---|---|
| Does positivity rise with area deprivation? | Logistic regression per condition, adjusted for age and season, errors clustered on person | Largest for elevated blood lead: odds ratio 1.45 per quintile (1.33 to 1.57). COVID-19 and RSV intervals include 1.0 |
| Did patient navigation speed up linkage? | Difference-in-differences Cox model, stratified by condition | Hazard ratio 1.63 (1.39 to 1.92). Built-in value 1.60 |
| Were the sites already diverging? | Trend test before launch | No clear evidence: 1.11 per year (0.98 to 1.26) |
| Are diabetes rates clustered in space? | Moran's I, 9,999 permutations | I = 0.48, p = 0.0001 |
| Does the method invent effects? | Likelihood ratio test on race and ethnicity, which has no built-in effect | None found, p = 0.24 |
| Can monthly volume be forecast? | Holt-Winters, tested on 12 unseen months | Average error 3.7 percent, against 6.4 percent for repeating last year |

![Linkage curves](../results/navigation_linkage_curves.png)

## Limits

- Real data would have confounding, missingness and clustering that this data lacks.
- Three navigation sites is a small number. A real evaluation should account for site-level variation.
- Covering every built-in value is reassuring but partly luck: about 1 in 20 intervals should miss.
- Deprivation is measured by area. It does not describe individuals.
