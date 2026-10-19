# Facilitation overcomes establishment limitation in hypersaline mangrove restoration

Analysis code for **Lazenby et al.** One R script,
[`Lazenby_mangrove_analysis.R`](Lazenby_mangrove_analysis.R), reproduces every
statistical result, table and figure in the manuscript and its supplement from
the deposited data.

## The study in one paragraph

*Avicennia germinans* propagules (n = 960) were planted in 160 plots of
20 × 20 cm at a hydrologically rehabilitated, hypersaline former salt-works at
Bahía Tomás, Guanacaste, Costa Rica. Treatments formed a 2 × 2 factorial of
organic matter input (OMI) and *Sesuvium* companion planting, with 40 plots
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

The repository holds **code only**. The data stay in a separate folder that is
not under version control:

```
<DATA_DIR>/                     e.g. D:/OneDrive - .../Hannah Lazenby
├── MetadataFINAL.xlsx          sheets: rawdata, precipitationdata, readme
├── Tide/                       NOAA CO-OPS tide predictions, station 9684403
│   └── CO-OPS__9684403__pr*.csv
└── output/                     written by the script (figures, tables, log)
```

The script finds the data folder through `DATA_DIR` in Section 0. To use a
different location without editing the script, set an environment variable,
for example in `~/.Renviron`:

```
LAZENBY_DATA_DIR=C:/path/to/data
```

If `DATA_DIR` does not exist, the script searches the working directory and up
to three parent folders instead, so it also runs when copied next to the data.

The NOAA tide files are freely available from
<https://tidesandcurrents.noaa.gov> (station 9684403, Puntarenas) and are not
redistributed.

## How to run

1. Install R (≥ 4.3). Missing CRAN packages are installed on the first run.
2. Check `DATA_DIR` in Section 0 (or set `LAZENBY_DATA_DIR`).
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

```mermaid
flowchart TD
    subgraph IN["Inputs (DATA_DIR)"]
        X["MetadataFINAL.xlsx<br/>rawdata sheet"]
        P["MetadataFINAL.xlsx<br/>precipitationdata sheet"]
        T["Tide/*.csv<br/>NOAA predictions"]
    end

    C0["§0 Configuration<br/>paths, final census, settings"] --> C1
    C1["§1 Packages, locate inputs,<br/>start log"] --> C2
    X --> C2["§2 Import and clean<br/>recode, integrity checks"]
    C2 --> C3["§3 Derived datasets"]

    C3 --> FD["final_dat<br/>final census only"]
    C3 --> GS["growth_surv<br/>live, measurable"]
    C3 --> DC["data_clean<br/>all censuses"]

    FD --> S5["§5 Establishment<br/>Firth logistic, bootstrap, bglmer"]
    DC --> S6["§6 Propagule fate<br/>chi-square"]
    GS --> S7["§7 Growth mixed models<br/>LMM height, GLMM leaves"]
    S7 --> S8["§8 Seasonality of increments"]
    P --> S8
    S7 --> S9["§9 Cumulative growth<br/>first to final census"]
    GS --> S10["§10 Trajectory summaries"]
    S9 --> S10
    FD --> S11["§11 Final size, density"]
    FD --> S12["§12 Pneumatophores, branching"]
    DC --> S13["§13 Emergence timing"]
    DC --> S14["§14 Cohort growth, dead = 0"]
    P --> S15["§15 Precipitation"]
    T --> S16["§16 Tides"]
    S17["§17 Site map<br/>Esri tiles"]

    S5 --> F3[/"Figure 3"/]
    S6 --> F4[/"Figure 4"/]
    S10 --> F5[/"Figure 5"/]
    S13 --> FS3[/"Figure S3"/]
    S14 --> FS6[/"Figure S6"/]
    S15 --> FS1[/"Figure S1"/]
    S16 --> FS2[/"Figure S2"/]
    S17 --> F1[/"Figure 1"/]

    S5 & S6 & S7 --> TB[/"tables/*.csv"/]
    C1 -.-> LOG[/"analysis_log.txt<br/>sessionInfo.txt"/]
```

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
