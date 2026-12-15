# Companion planting and mangrove sediment inoculation overcome establishment limitation in hypersaline mangrove restoration

Analysis code for **Lazenby et al.** One R script,
[`Lazenby_mangrove_analysis.R`](Lazenby_mangrove_analysis.R), reproduces every
statistical result, table and figure in the manuscript and its supplement from
the deposited data.

## The study in one paragraph

*Avicennia germinans* propagules (n = 960) were planted in 160 plots of
20 × 20 cm at a hydrologically rehabilitated, hypersaline former salt-works at
Bahía Tomás, Guanacaste, Costa Rica. Treatments formed a 2 × 2 factorial of
organic matter inoculation (OMI) with live sediment from an intact mangrove and *Sesuvium* companion planting, with 40 plots
(240 propagules) per treatment. Individuals were censused 13 times
(5 Sep 2025 to 12 Aug 2026) for survival, height, leaf number, branching and
pneumatophores.

| Raw code | Label       | OMI | *Sesuvium* |
|----------|-------------|:---:|:----------:|
| T3       | Control     | 0   | 0          |
| T1       | OMI         | 1   | 0          |
| T2       | Sesuvium    | 0   | 1          |
| T4       | OMI + Sesuvium | 1 | 1          |

## Code and data are kept apart

The repository holds **code only**. The data are archived separately (see
How to cite) and are not under version control. Put them in one folder:

```
<data folder>/
├── MetadataFINAL.xlsx          sheets: rawdata, precipitationdata, readme
├── Tide/                       NOAA CO-OPS tide predictions, station 9684403
│   └── CO-OPS__9684403__pr*.csv
└── output/                     written by the script (figures, tables, log)
```

Then tell the script where that folder is, in one of these ways:

- **Simplest:** name the folder `data` and place it inside the repository
  folder (it is ignored by git), then run the script from the repository
  folder.
- **Anywhere else:** set the environment variable `LAZENBY_DATA_DIR`. Open
  your R environment file with `usethis::edit_r_environ()` (or
  `file.edit("~/.Renviron")`), add one line such as

  ```
  LAZENBY_DATA_DIR="C:/path/to/data"
  ```

  and restart R.
- **Per computer, without editing the script:** create a file
  `local_paths.R` next to the script containing, for example,
  `LOCAL_DATA_DIR <- "C:/path/to/data"`. Several folders can be listed with
  `c(...)`; the first that exists is used. The file is ignored by git.

If none of these is found, the script searches the working directory and up to
three parent folders for `MetadataFINAL.xlsx`, so it also runs when copied
next to the data.

The NOAA tide files are freely available from
<https://tidesandcurrents.noaa.gov> (station 9684403, Puntarenas) and are not
redistributed.

## How to run

1. Install R (≥ 4.3; the published results were produced with R 4.6.1, see
   `sessionInfo.txt`). Missing CRAN packages are installed on the first run.
2. Put the data in `data/` or set `LAZENBY_DATA_DIR` (see above).
3. Start a fresh R session and source the whole script, either in RStudio or
   from a terminal:
   ```
   Rscript Lazenby_mangrove_analysis.R
   ```
4. Runtime is about 5 to 10 minutes. The slowest steps are the cluster
   bootstrap (Section 5) and the mixed models (Section 7). The site map
   (Section 17) needs an internet connection the first time to download
   basemap tiles; set `RUN_MAP <- FALSE` to skip it.

## Workflow

The script runs top to bottom in four stages. Section numbers (§) match the
headings in the script; the table below explains each one.

```mermaid
flowchart LR
    IN["<b>Data</b><br/>MetadataFINAL.xlsx<br/>Tide/*.csv"]
    PREP["<b>1. Prepare</b><br/>§0–3<br/>settings, import,<br/>clean, check"]
    SURV["<b>2. Survival</b><br/>§5–6<br/>establishment, fate"]
    GROW["<b>3. Growth</b><br/>§7–14<br/>models, timing,<br/>final size"]
    SITE["<b>4. Site context</b><br/>§15–17<br/>rain, tides, map"]
    OUT["<b>output/</b><br/>figures, tables,<br/>log"]

    IN --> PREP
    PREP --> SURV --> OUT
    PREP --> GROW --> OUT
    PREP --> SITE --> OUT
```

| Stage | Produces |
|---|---|
| 1. Prepare | Clean dataset; stops if the data fail any check |
| 2. Survival | Figures 3 and 4 |
| 3. Growth | Figures 5, S3 and S6 |
| 4. Site context | Figures 1, S1 and S2 |

## Logic, section by section

| § | What it does | Why |
|---|---|---|
| 0 | All settings: data paths, `FINAL_CENSUS`, bootstrap size, priors, seeds, exclusions. | The only section that should ever need editing. The final census is fixed by date, so adding data cannot silently change results. |
| 1 | Loads packages, locates the inputs, creates `output/`, copies all console output to `analysis_log.txt`. | Every run leaves a complete, dated record. |
| 2 | Reads `rawdata` with declared column types, recodes height (`*` = alive without leaves), branching and pneumatophores, merges the two-day first census, builds unique IDs, applies one documented correction. Stops if any integrity check fails. | Raw `id` and `base` repeat in every treatment, so `uid` (treatment + id) and `plot_id` (treatment + base) are created as the true units. Checks stop the script rather than fit models to faulty data. |
| 3 | Builds `growth_surv` (live, measurable), `growth_mod` (same, Control removed) and `final_dat`. | Growth uses survivors only. Control is dropped from growth models because only two Control individuals ever had a measurable height. |
| 5 | **Establishment** (alive at final census). Firth logistic regression, nested likelihood ratio test of OMI × *Sesuvium*, Tukey contrasts, an additive-scale contrast with a cluster bootstrap over plots, and a `bglmer` GLMM with a plot random intercept plus a prior sensitivity sweep. | Control has 0/240 survivors (complete separation), which breaks ordinary logistic regression; Firth and weakly informative priors fix that. The bootstrap resamples whole plots because propagules in a plot are not independent. A logit-scale interaction is not proof of synergy, so synergy is tested on the probability scale. |
| 6 | **Propagule fate**: never germinated, germinated then died, survived. Chi-square with a Monte Carlo p-value. | Separates failure to germinate from later mortality. |
| 7 | **Growth**: height LMM and leaf-number Poisson GLMM, random effects `(1 | plot_id/uid)`; slopes per treatment with `emtrends`; re-check of slopes using time since emergence; Poisson vs negative binomial comparison. | Repeated measures on individuals nested in plots. The time-since-emergence check rules out late emergers driving the slope differences. |
| 8 | Height increments between consecutive censuses vs rainfall and plant age (supplementary). | Age and calendar time are nearly collinear, so increments are used to ask whether growth is seasonal. |
| 9 | **Cumulative change** from first to final census, by treatment (ANOVA + Tukey). | Individuals must be measured at both censuses; one documented herbivory case is excluded (`DELTA_EXCLUDE`). |
| 10 | Assembles Figure 5 (trajectories A–B, cumulative change C–D). | |
| 11 | Final-census height and leaves, survivors per plot, and density vs height correlations. | Checks whether crowding explains smaller plants in OMI + *Sesuvium*. |
| 12 | Pneumatophore and branching summaries. | |
| 13 | **Emergence timing**: Kruskal–Wallis and pairwise Wilcoxon on first census alive. | Tests whether the combined treatment emerged later. |
| 14 | **Cohort growth** with dead individuals scored as 0. | Combines survival and growth into yield per propagule planted (Figure S6). |
| 15 | Monthly rainfall from the daily record. | Site context (Figure S1). |
| 16 | NOAA tide predictions over the study period, with gap checks. | Site context (Figure S2). |
| 17 | Site map from Esri imagery with an inset of Costa Rica. | Figure 1. Tiles are cached in `output/tile_cache`. |
| 18 | Writes `sessionInfo.txt`. | Records R and package versions for reproducibility. |

## Outputs

All written to `OUT_DIR` (default `<DATA_DIR>/output`):

| File | Content |
|---|---|
| `Figure1_SiteMap.png` / `.pdf` | Study site map |
| `Figure3_Establishment.tiff` | Establishment probability by treatment |
| `Figure4_Fate.tiff` | Propagule fate |
| `Figure5_Growth_4panel.tiff` | Growth trajectories and cumulative change |
| `FigureS1_Precipitation.tiff` | Monthly rainfall |
| `FigureS2_Tidal.tiff` | Tidal predictions |
| `FigureS3_EmergenceTiming.tiff` | First emergence |
| `FigureS6_CohortGrowth.tiff` | Cohort-level growth (dead = 0) |
| `tables/*.csv` | Establishment probabilities, fate counts, height slopes |
| `analysis_log.txt` | Full console output of the run |
| `sessionInfo.txt` | R and package versions |

Figure 2 (plot layout) and Figures S4–S5 (photographs) are not produced by code.

## Conventions

- `uid` identifies an individual propagule; `plot_id` identifies a plot.
- Growth analyses use survivors only; a dead = 0 version is Figure S6.
- Control is shown in growth figures for reference but excluded from growth models.
- TIFF figures are 600 dpi with LZW compression.
- Mixed-model tests and all `emmeans`/`emtrends` results use Satterthwaite
  degrees of freedom (set with `emm_options(lmer.df = "satterthwaite")` in
  Section 1), so the output is the same whether or not `pbkrtest` is installed.

## How to cite

If you use this code, please cite the paper and the archived code and data:

- Lazenby H, Chavarría Díaz MM, Cotton PA, Masselink T, Puschendorf R (in revision) Companion planting and mangrove sediment
  inoculation overcome establishment limitation in hypersaline mangrove
  restoration. *Restoration Ecology*. DOI: TO BE ADDED
- Code: Zenodo, https://doi.org/10.5281/zenodo.25240745
- Data: Zenodo, DOI: TO BE ADDED

## Licence

The code is released under the MIT licence (see [`LICENSE`](LICENSE)).
