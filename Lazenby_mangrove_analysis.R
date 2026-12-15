################################################################################
##
##  COMPANION PLANTING AND MANGROVE SEDIMENT INOCULATION OVERCOME
##  ESTABLISHMENT LIMITATION IN HYPERSALINE MANGROVE RESTORATION
##
##  Lazenby et al. -- complete analysis and figure code
##
##  This single script reproduces every statistical result, table and figure
##  in the manuscript and its supplement, from the deposited data alone.
##
################################################################################
##
##  WHAT THE STUDY IS
##  Avicennia germinans propagules (n = 960; 240 per treatment) were planted
##  in 160 plots of 20 x 20 cm (40 per treatment, up to six propagules per
##  plot) at a hydrologically rehabilitated, hypersaline former salt-works at
##  Bahia Tomas, Guanacaste, Costa Rica. Treatments formed a 2 x 2 factorial:
##
##      raw code   label used here     OMI   Sesuvium companion planting
##      T3         Control              0     0
##      T1         OMI                  1     0
##      T2         Sesuvium             0     1
##      T4         OMI + Sesuvium       1     1
##
##  Individuals were censused 13 times (5/6 Sep 2025 to 12 Aug 2026) for
##  survival, height, leaf number, branching and pneumatophores.
##
##  INPUT FILES (kept in the data folder DATA_DIR, Section 0)
##    MetadataFINAL.xlsx   sheets used:
##                           "rawdata"            one row per propagule per census
##                           "precipitationdata"  daily rainfall at the site
##                           "readme"             column-by-column dictionary
##    Tide/                folder of NOAA CO-OPS high/low tide prediction CSVs
##                         for Station 9684403 (Puntarenas), file names
##                         beginning "CO-OPS__9684403__pr". These are freely
##                         available from https://tidesandcurrents.noaa.gov and
##                         are not redistributed with the data.
##
##  OUTPUTS (all written to OUT_DIR, default "output/" inside DATA_DIR)
##    Figure1_SiteMap.png / .pdf          study site map      (Section 17)
##    Figure3_Establishment.tiff          establishment       (Section 5)
##    Figure4_Fate.tiff                   propagule fate      (Section 6)
##    Figure5_Growth_4panel.tiff          growth              (Section 10)
##    FigureS1_Precipitation.tiff         rainfall            (Section 15)
##    FigureS2_Tidal.tiff                 tidal predictions   (Section 16)
##    FigureS3_EmergenceTiming.tiff       first emergence     (Section 13)
##    FigureS6_CohortGrowth.tiff          cohort-level growth (Section 14)
##    tables/*.csv                        key result tables
##    analysis_log.txt                    full console output of this run
##    sessionInfo.txt                     R and package versions used
##  Figure 2 (plot layout) and Figures S4-S5 (photographs) are not generated
##  by code.
##
##  HOW TO RUN
##    1. Tell the script where the data folder (MetadataFINAL.xlsx and
##       Tide/) is: a local_paths.R file, the LAZENBY_DATA_DIR environment
##       variable, or a "data" folder in the working directory (Section 0).
##       Otherwise the inputs are searched for in the working directory and
##       up to three folders above it.
##    2. Restart R (Session > Restart R) so no stale objects are present.
##    3. Source the whole script. Missing CRAN packages are installed on the
##       first run. Runtime is roughly 5-10 minutes; the slowest steps are
##       the cluster bootstrap (Section 5) and the mixed models (Section 7).
##    The site map (Section 17) downloads basemap tiles and needs an internet
##    connection the first time; tiles are cached afterwards. Set RUN_MAP to
##    FALSE in Section 0 to skip it.
##
##  CONVENTIONS USED THROUGHOUT
##    * "uid" (treatment + id) identifies an individual propagule. The raw
##      "id" column (e.g. "1a") repeats in every treatment, so on its own it
##      is NOT a valid grouping variable for repeated measures.
##    * "plot_id" (treatment + base) identifies a 20 x 20 cm plot. "base"
##      (1-40) likewise repeats in every treatment.
##    * Growth analyses use survivors only: an individual contributes its
##      measurements while alive; dead individuals are not set to zero
##      (a cohort-level, dead = 0 version is given as Figure S6).
##    * Control is shown in growth figures for reference but excluded from
##      growth models (only two Control individuals ever produced a
##      measurable height, and none survived to the final census).
##
################################################################################


################################################################################
## 0. CONFIGURATION -- the only section that should need editing
################################################################################

## Data folder holding MetadataFINAL.xlsx and Tide/. The data are not part
## of this repository. The folder is taken from, in order:
##   1. LOCAL_DATA_DIR, set in an optional file "local_paths.R" kept next to
##      this script (or in the working directory). The file is ignored by git,
##      so each user can name their own folder(s) there without editing this
##      script, e.g.  LOCAL_DATA_DIR <- "C:/path/to/data"
##   2. the environment variable LAZENBY_DATA_DIR (e.g. a line in ~/.Renviron)
##   3. a folder called "data" inside the working directory.
## The first one that exists is used. If none does, the search in Section 1
## is used instead.
LOCAL_DATA_DIR <- character(0)
script_dir <- tryCatch(dirname(normalizePath(sys.frame(1)$ofile)),   # source()
                       error = function(e) NA_character_)
if (is.na(script_dir)) {                                              # Rscript
  file_arg <- sub("^--file=", "", grep("^--file=", commandArgs(), value = TRUE))
  if (length(file_arg)) script_dir <- dirname(normalizePath(file_arg[1]))
}
local_file <- file.path(c(if (!is.na(script_dir)) script_dir, "."), "local_paths.R")
local_file <- local_file[file.exists(local_file)]
if (length(local_file)) source(local_file[1], local = TRUE)

DATA_DIR <- c(LOCAL_DATA_DIR, Sys.getenv("LAZENBY_DATA_DIR"), "data")
DATA_DIR <- DATA_DIR[nzchar(DATA_DIR) & dir.exists(DATA_DIR)][1]   # first one that exists; NA if none

## Input locations. Leave as NA to have the script look for them
## automatically: first in DATA_DIR, then in the working directory and up to
## three parent folders (so it also runs from a "Manuscript/RCode" subfolder
## when the data sit higher up). Otherwise give a full path, using forward
## slashes on Windows, e.g. "C:/path/to/data/MetadataFINAL.xlsx".
DATA_FILE <- NA                     # MetadataFINAL.xlsx
TIDE_DIR  <- NA                     # folder holding the NOAA tide CSVs
OUT_DIR   <- NA                     # every output is written here; NA =
                                    # "output" inside DATA_DIR (or inside the
                                    # working directory if DATA_DIR is absent)

## Final census. Establishment, propagule fate and all final-census
## comparisons are evaluated at this date. Set explicitly rather than taken
## as max(date) so that adding data can never silently change the results.
## "2026-08-12" = full 13-census series (as reported in the manuscript)
## "2026-05-04" = first 10 censuses only (Sep 2025 to May 2026)
FINAL_CENSUS <- as.Date("2026-08-12")

## Key field dates (used to annotate Figures S1 and S2)
COHORT1_PLANTED  <- as.Date("2025-07-21")
COHORT2_PLANTED  <- as.Date("2025-08-11")
MONITORING_START <- as.Date("2025-09-05")

## Individuals excluded from the cumulative-growth (delta) analysis, with
## the reason. Listed by uid so the exclusion is explicit and auditable.
DELTA_EXCLUDE <- c("OMI + Sesuvium 27a")  # documented herbivory event;
                                          # net height loss of 0.3 cm

## Analysis settings
BOOT_B          <- 5000                 # cluster-bootstrap replicates
PRIOR_SD        <- 3                    # SD of Normal(0, SD) prior on bglmer
                                        # fixed effects (main fit)
PRIOR_SD_SWEEP  <- c(1.5, 3, 5, 10)     # prior sensitivity check
SEED_BOOT       <- 1
SEED_CHISQ      <- 123

RUN_MAP   <- TRUE    # Section 17: needs internet on first run
RUN_TIDES <- TRUE    # Section 16: needs the NOAA CSVs in TIDE_DIR


################################################################################
## 1. PACKAGES AND OUTPUT FOLDERS
################################################################################

rm(list = setdiff(ls(), c("DATA_DIR", "DATA_FILE", "TIDE_DIR", "OUT_DIR", "FINAL_CENSUS",
                          "COHORT1_PLANTED", "COHORT2_PLANTED",
                          "MONITORING_START", "DELTA_EXCLUDE", "BOOT_B",
                          "PRIOR_SD", "PRIOR_SD_SWEEP", "SEED_BOOT",
                          "SEED_CHISQ", "RUN_MAP", "RUN_TIDES")))

## Locate the inputs -----------------------------------------------------------
## Search DATA_DIR, then the working directory and up to three parent
## folders. Excel lock files ("~$MetadataFINAL.xlsx", present while the
## workbook is open) are ignored.
if (!dir.exists(DATA_DIR)) DATA_DIR <- NA
search_dirs <- unique(normalizePath(
  c(if (!is.na(DATA_DIR)) DATA_DIR, ".", "..", "../..", "../../.."),
  winslash = "/", mustWork = FALSE))
search_dirs <- search_dirs[dir.exists(search_dirs)]

if (is.na(OUT_DIR)) {
  OUT_DIR <- if (!is.na(DATA_DIR)) file.path(DATA_DIR, "output") else "output"
}

if (is.na(DATA_FILE)) {
  hits <- unlist(lapply(search_dirs, function(d)
    list.files(d, pattern = "^MetadataFINAL.*\\.xlsx$", full.names = TRUE)))
  hits <- hits[!grepl("^~\\$", basename(hits))]
  if (!length(hits)) {
    stop("MetadataFINAL.xlsx not found in the working directory (", getwd(),
         ") or its parent folders. Set DATA_FILE in Section 0 to its full path.")
  }
  DATA_FILE <- hits[1]                   # nearest folder wins
}
if (!file.exists(DATA_FILE)) stop("DATA_FILE does not exist: ", DATA_FILE)

if (RUN_TIDES && is.na(TIDE_DIR)) {
  tide_hits <- unlist(lapply(search_dirs, function(d) {
    cand <- c(d, file.path(d, "Tide"))
    cand[vapply(cand, function(x) length(list.files(x, pattern = "^CO-OPS__9684403__pr")) > 0,
                logical(1))]
  }))
  if (length(tide_hits)) {
    TIDE_DIR <- tide_hits[1]
  } else {
    warning("No NOAA tide files found; Figure S2 will be skipped. ",
            "Set TIDE_DIR in Section 0 to the folder holding them.")
    RUN_TIDES <- FALSE
  }
}

core_packages <- c(
  "tidyverse",  # data handling and ggplot2 graphics
  "readxl",     # reading the .xlsx workbook
  "lme4",       # (G)LMMs: lmer, glmer, glmer.nb
  "lmerTest",   # Satterthwaite df and Type III tests for lmer
  "emmeans",    # marginal means, contrasts and slopes (emtrends)
  "logistf",    # Firth penalised logistic regression
  "blme",       # bglmer: GLMM with weakly informative priors
  "cowplot",    # multi-panel figure assembly
  "scales",     # axis label formatting
  "Hmisc"       # mean_cl_normal() used by stat_summary in Figure 5
)
map_packages <- c("sf", "terra", "maptiles", "tidyterra", "ggspatial")

needed  <- c(core_packages, if (RUN_MAP) map_packages)
missing <- needed[!needed %in% rownames(installed.packages())]
if (length(missing)) install.packages(missing, repos = "https://cloud.r-project.org")

invisible(lapply(core_packages, library, character.only = TRUE))

## English month names whatever the computer's language, so figure labels
## ("%b %Y") are identical on every machine.
invisible(Sys.setlocale("LC_TIME", "C"))

## Satterthwaite df for every emmeans/emtrends call on lmer models, matching
## the Type III tests from lmerTest. Without this, emmeans switches to
## Kenward-Roger whenever the pbkrtest package happens to be installed, so the
## reported df would depend on the computer. Estimates and p-values agree.
emm_options(lmer.df = "satterthwaite")

## Hmisc and MASS (loaded by lme4 internals) mask dplyr::select/summarize.
## dplyr::select() is therefore always written in full below.

dir.create(OUT_DIR, showWarnings = FALSE, recursive = TRUE)
dir.create(file.path(OUT_DIR, "tables"), showWarnings = FALSE)

## Copy everything printed to the console into a log file as well.
log_con <- file(file.path(OUT_DIR, "analysis_log.txt"), open = "wt")
sink(log_con, split = TRUE)
cat("Run started:", format(Sys.time()), "\n")
cat("Data file  :", normalizePath(DATA_FILE, winslash = "/"), "\n")
cat("Tide folder:", if (RUN_TIDES) normalizePath(TIDE_DIR, winslash = "/") else "(skipped)", "\n")
cat("Final census:", format(FINAL_CENSUS), "\n")

## Small helpers ---------------------------------------------------------------

section <- function(title) {
  cat("\n", strrep("=", 78), "\n", title, "\n", strrep("=", 78), "\n", sep = "")
}

## Consistent TIFF export: 600 dpi, LZW compression, white 10 mm margin.
save_tiff <- function(plot, file, width, height) {
  p <- plot + theme(plot.margin     = margin(10, 10, 10, 10, "mm"),
                    plot.background = element_rect(fill = "white", colour = NA))
  ggsave(file.path(OUT_DIR, file), plot = p, device = "tiff",
         width = width, height = height, units = "mm", dpi = 600,
         compression = "lzw", bg = "white")
  cat("saved:", file, "\n")
}

save_table <- function(df, file) {
  write.csv(df, file.path(OUT_DIR, "tables", file), row.names = FALSE)
}

## Treatment order, colours and line types shared by all figures
treat_levels <- c("Control", "OMI", "Sesuvium", "OMI + Sesuvium")
treat_cols   <- c("Control"        = "#7F7F7F",
                  "OMI"            = "#8B5E3C",
                  "Sesuvium"       = "#4CAF50",
                  "OMI + Sesuvium" = "#D4A017")
treat_lty    <- c("Control" = "dashed", "OMI" = "solid",
                  "Sesuvium" = "solid", "OMI + Sesuvium" = "solid")
## Legend labels with Sesuvium in italics
treat_labels <- c("Control", "OMI",
                  expression(italic("Sesuvium")),
                  expression("OMI + " * italic("Sesuvium")))


################################################################################
## 2. DATA IMPORT AND CLEANING
################################################################################
section("2. DATA IMPORT AND CLEANING")

## Column types are declared explicitly. Without this, read_excel guesses
## from the first rows and silently turns text entries in later rows of
## "notes" and "branching" into NA, with dozens of warnings.
raw <- read_excel(
  DATA_FILE, sheet = "rawdata",
  col_types = c(date = "date", treatment = "text", id = "text",
                survival = "numeric", leaf_nr = "numeric",
                height_cm = "text", pest_damage = "text",
                pneumatophore = "text", branching = "text",
                crab_burrow_photo_presence = "text", notes = "text",
                base = "numeric")
)

## height_cm coding (readme): a number = height in cm; "*" = alive but no
## leaves yet (height not measurable); "0" = dead. Check that "*" only ever
## occurs on live propagules with zero leaves.
cat("\nNon-numeric height_cm values (expect '*' with survival = 1, leaf_nr = 0):\n")
print(raw %>%
        filter(is.na(suppressWarnings(as.numeric(height_cm)))) %>%
        count(height_cm, survival, leaf_nr))

## branching: number of branches; "n/a" = dead. One cell is recorded as "?"
## (uncertain) and is treated as missing.
cat("\nNon-numeric branching values (set to NA):\n")
print(raw %>%
        filter(is.na(suppressWarnings(as.numeric(branching)))) %>%
        count(branching, survival))

data_clean <- raw %>%
  mutate(
    id        = trimws(id),                 # one id is entered as "17 b"
    date      = as.Date(date),
    survival  = as.numeric(survival),
    height_cm = suppressWarnings(as.numeric(height_cm)),   # "*" -> NA
    leaf_nr   = as.numeric(leaf_nr),
    branching = suppressWarnings(as.numeric(branching)),   # "n/a", "?" -> NA
    treatment = factor(treatment, levels = c("T3", "T1", "T2", "T4"),
                       labels = treat_levels),
    ## pneumatophore: "no"/"0"/"o" = absent; "yes" = present; "n/a" = dead
    pneumatophore_clean = factor(case_when(
      pneumatophore %in% c("no", "0", "o") ~ "No",
      pneumatophore == "yes"               ~ "Yes",
      TRUE                                 ~ NA_character_),
      levels = c("No", "Yes")),
    ## Census 1 took two days (5 and 6 Sep 2025); treat as one round.
    round_date = if_else(format(date, "%m-%d") == "09-06", date - 1, date),
    round_num  = as.integer(factor(round_date, levels = sort(unique(round_date)))),
    round_lab  = format(round_date, "%d %b %Y"),
    uid        = paste(treatment, id),      # unique individual
    plot_id    = paste(treatment, base)     # unique 20 x 20 cm plot
  )

## Documented data correction: OMI 27a, census 5, transcribed as 7.5
## leaves; the field sheet reads 7. Applied here so the change is visible.
data_clean <- data_clean %>%
  mutate(leaf_nr = if_else(treatment == "OMI" & id == "27a" & round_num == 5,
                           7, leaf_nr))

## Integrity checks: stop rather than fit models to faulty data.
stopifnot(
  all(data_clean$survival %in% c(0, 1)),
  all(data_clean$leaf_nr %% 1 == 0, na.rm = TRUE),     # whole leaf counts
  n_distinct(data_clean$uid) == 960,
  n_distinct(data_clean$plot_id) == 160,
  !any(is.na(data_clean$treatment)),
  all(count(data_clean, uid)$n == n_distinct(data_clean$round_num)),
  FINAL_CENSUS %in% data_clean$round_date
)

census_dates <- sort(unique(data_clean$round_date))
ivals <- as.numeric(diff(census_dates))
cat("\nrows:", nrow(data_clean),
    "| censuses:", length(census_dates),
    "| individuals:", n_distinct(data_clean$uid),
    "| plots:", n_distinct(data_clean$plot_id), "\n")
cat("census dates:", paste(format(census_dates, "%d %b %Y"), collapse = ", "), "\n")
cat("census interval: mean", round(mean(ivals), 1), "d, range",
    min(ivals), "-", max(ivals), "d; monitoring span",
    as.numeric(max(census_dates) - min(census_dates)), "d\n")

## Restrict to censuses up to and including the chosen final census.
data_clean <- data_clean %>% filter(round_date <= FINAL_CENSUS)


################################################################################
## 3. DERIVED DATASETS
################################################################################

## Growth, survivors only: live individuals with a measurable height.
growth_surv <- data_clean %>%
  filter(survival == 1, !is.na(height_cm), !is.na(leaf_nr))

## Growth models exclude Control (see header).
growth_mod <- growth_surv %>%
  filter(treatment != "Control") %>%
  mutate(treatment   = droplevels(treatment),
         round_num_c = round_num - mean(round_num))   # centred for the GLMM

cat("\nGrowth data (survivors, all treatments):", nrow(growth_surv), "obs from",
    n_distinct(growth_surv$uid), "individuals\n")
cat("Growth models (Control excluded):      ", nrow(growth_mod), "obs from",
    n_distinct(growth_mod$uid), "individuals in",
    n_distinct(growth_mod$plot_id), "plots\n")

## Final census, with the two factorial indicator variables.
final_dat <- data_clean %>% filter(round_date == FINAL_CENSUS)

establishment_data <- final_dat %>%
  mutate(OMI      = factor(as.integer(treatment %in% c("OMI", "OMI + Sesuvium"))),
         Sesuvium = factor(as.integer(treatment %in% c("Sesuvium", "OMI + Sesuvium"))))

cat("\nSurvivors at final census:\n")
print(table(final_dat$treatment, final_dat$survival, dnn = c("", "alive")))


################################################################################
## 4. SITE MAP: see Section 17 (run last, as it needs an internet connection)
################################################################################


################################################################################
## 5. ESTABLISHMENT  -> FIGURE 3
##
## Establishment = alive at the final census. Control has 0/240 survivors,
## which causes complete separation in ordinary logistic regression, so a
## Firth penalised-likelihood model is used. The OMI x Sesuvium interaction
## is then examined three ways:
##   (a) Firth nested likelihood ratio test (interaction on the logit scale)
##   (b) the additive-scale contrast (observed combined vs. the sum of the
##       two single-treatment effects), with a cluster bootstrap that
##       resamples whole plots to respect clustering of up to six propagules
##       per plot
##   (c) a Bayesian-penalised GLMM (bglmer) with plot as a random intercept.
## A significant logit-scale interaction shows that the effects are not
## additive on the log-odds scale; it does not by itself show synergy.
## Synergy (combined > additive expectation on the probability scale) is
## evaluated directly in (b).
################################################################################
section("5. ESTABLISHMENT")

## (a) Firth logistic regression ---------------------------------------------
establishment_model <- logistf(survival ~ OMI * Sesuvium, data = establishment_data)
summary(establishment_model)

## Likelihood ratio test of the whole model is reported in the summary above
## ("Likelihood ratio test = ... on 3 df"). Nested test of the interaction:
m_add <- logistf(survival ~ OMI + Sesuvium, data = establishment_data)
cat("\nNested LRT, additive vs interaction model:\n")
print(anova(m_add, establishment_model))

## Estimated establishment probability per treatment (95% CI)
emm_establishment <- emmeans(establishment_model, ~ OMI * Sesuvium, type = "response")

est_table <- as.data.frame(emm_establishment) %>%
  mutate(Treatment = factor(case_when(
    OMI == 0 & Sesuvium == 0 ~ "Control",
    OMI == 1 & Sesuvium == 0 ~ "OMI",
    OMI == 0 & Sesuvium == 1 ~ "Sesuvium",
    OMI == 1 & Sesuvium == 1 ~ "OMI + Sesuvium"), levels = treat_levels)) %>%
  arrange(Treatment) %>%
  dplyr::select(Treatment, prob, lower.CL, upper.CL)

cat("\nEstablishment probability (%):\n")
print(est_table %>% mutate(across(where(is.numeric), ~ round(100 * .x, 2))))
save_table(est_table, "establishment_probabilities.csv")

## Tukey-adjusted pairwise contrasts (odds ratios)
est_pairs <- contrast(emm_establishment, method = "pairwise", adjust = "tukey")
print(est_pairs)

## (b) Additive-scale contrast and cluster bootstrap ---------------------------
## Additive expectation = P(OMI) + P(Sesuvium) - P(Control).
## Contrast = observed P(OMI + Sesuvium) - additive expectation.
## Positive = synergy; negative = the combination does less than the sum of
## its parts.
pr <- setNames(est_table$prob, as.character(est_table$Treatment))
additive_expectation <- pr["OMI"] + pr["Sesuvium"] - pr["Control"]
cat("\nAdditive-scale check (model estimates):\n")
cat("  additive expectation :", round(100 * additive_expectation, 1), "%\n")
cat("  observed combined    :", round(100 * pr["OMI + Sesuvium"], 1), "%\n")
cat("  contrast (obs - exp) :",
    round(100 * (pr["OMI + Sesuvium"] - additive_expectation), 1), "percentage points\n")

## Bootstrap: resample plots with replacement within each treatment and
## recompute the raw-proportion contrast. Percentile 95% CI.
plot_counts <- establishment_data %>%
  group_by(treatment, plot_id) %>%
  summarise(k = sum(survival), n = n(), .groups = "drop")

additive_contrast <- function(d) {
  p <- d %>% group_by(treatment) %>% summarise(p = sum(k) / sum(n), .groups = "drop")
  p <- setNames(p$p, as.character(p$treatment))
  unname(p["OMI + Sesuvium"] - p["OMI"] - p["Sesuvium"] + p["Control"])
}

set.seed(SEED_BOOT)
obs_contrast <- additive_contrast(plot_counts)
boot_contrast <- replicate(BOOT_B, additive_contrast(
  plot_counts %>% group_by(treatment) %>%
    slice_sample(prop = 1, replace = TRUE) %>% ungroup()))

cat("\nCluster bootstrap of the additive-scale contrast (B =", BOOT_B, "plots resampled):\n")
cat("  observed contrast:", round(100 * obs_contrast, 2), "pp\n")
cat("  95% CI           :", round(100 * quantile(boot_contrast, 0.025), 1), "to",
    round(100 * quantile(boot_contrast, 0.975), 1), "pp\n")
cat("  proportion of replicates >= 0:", round(mean(boot_contrast >= 0), 4), "\n")

## (c) bglmer with plot random intercept ---------------------------------------
## A standard GLMM fails for the same separation reason as plain logistic
## regression. bglmer places an independent Normal(0, PRIOR_SD) prior on each
## fixed effect (cov = diag(PRIOR_SD^2)), which keeps the Control estimate
## finite while modelling plot-level clustering. The prior value is injected
## with bquote() because blme evaluates the prior expression lazily.
fit_bglmer <- function(formula, sd, n_fixef) {
  eval(bquote(bglmer(.(formula), family = binomial, data = establishment_data,
                     fixef.prior = normal(cov = diag(.(sd^2), .(n_fixef))),
                     control = glmerControl(optimizer = "bobyqa",
                                            optCtrl = list(maxfun = 2e5)))))
}

m_bglmer_int <- fit_bglmer(survival ~ OMI * Sesuvium + (1 | plot_id), PRIOR_SD, 4)
m_bglmer_add <- fit_bglmer(survival ~ OMI + Sesuvium + (1 | plot_id), PRIOR_SD, 3)
summary(m_bglmer_int)
cat("\nbglmer LRT of the interaction (plot random intercept):\n")
print(anova(m_bglmer_add, m_bglmer_int))

## Prior sensitivity: the sign of the interaction should not depend on the
## prior. With very weak priors (SD = 10) the Control intercept is barely
## constrained, the model approaches the separation problem again, and a
## convergence warning is expected; the magnitude there is not meaningful.
cat("\nPrior sensitivity of the bglmer interaction coefficient (logit scale):\n")
prior_sweep <- t(sapply(PRIOR_SD_SWEEP, function(s) {
  m <- fit_bglmer(survival ~ OMI * Sesuvium + (1 | plot_id), s, 4)
  c(prior_sd = s, interaction = unname(fixef(m)["OMI1:Sesuvium1"]))
}))
print(as.data.frame(prior_sweep))

## Figure 3 --------------------------------------------------------------------
## Compact letter display. The letters below are those implied by the Tukey
## contrasts above (Control differs from all; OMI and Sesuvium do not differ;
## OMI + Sesuvium differs from both). The check stops the script if the
## data ever change so that the letters would no longer be correct.
pv <- as.data.frame(est_pairs)$p.value
names(pv) <- as.data.frame(est_pairs)$contrast
sig <- pv < 0.05
expected_pattern <- c(TRUE, TRUE, TRUE, FALSE, TRUE, TRUE)  # order of est_pairs
if (!identical(unname(sig), expected_pattern)) {
  stop("Tukey results no longer match letters a/b/b/c in Figure 3; update sig_labels.")
}
sig_labels <- est_table %>%
  mutate(label = c("a", "b", "b", "c"), y = upper.CL + 0.03)

p_est <- ggplot(est_table, aes(x = Treatment, y = prob)) +
  geom_errorbar(aes(ymin = lower.CL, ymax = upper.CL), width = 0.15, linewidth = 0.6) +
  geom_point(aes(colour = Treatment), size = 2.7) +
  geom_text(data = sig_labels, aes(y = y, label = label), size = 3.5) +
  scale_colour_manual(values = treat_cols) +
  scale_y_continuous(labels = percent_format(accuracy = 1), limits = c(0, 0.60),
                     expand = expansion(mult = c(0, 0.03))) +
  labs(x = NULL, y = "Establishment probability") +
  theme_classic(base_size = 12) +
  theme(legend.position = "none")

save_tiff(p_est, "Figure3_Establishment.tiff", 170, 110)


################################################################################
## 6. PROPAGULE FATE  -> FIGURE 4
##
## Each propagule is classified once, over the whole monitoring period, as:
##   never germinated  : never recorded alive
##   germinated, died  : recorded alive at least once, dead at final census
##   survived          : alive at the final census
################################################################################
section("6. PROPAGULE FATE")

fate_data <- data_clean %>%
  group_by(uid, treatment) %>%
  summarise(ever_alive  = max(survival),
            alive_final = any(round_date == FINAL_CENSUS & survival == 1),
            .groups = "drop") %>%
  mutate(fate = factor(case_when(
    ever_alive == 0 ~ "Never germinated",
    !alive_final    ~ "Germinated, died",
    alive_final     ~ "Survived"),
    levels = c("Never germinated", "Germinated, died", "Survived")))

fate_table <- table(fate_data$treatment, fate_data$fate)
print(fate_table)
print(round(100 * prop.table(fate_table, 1), 1))
save_table(as.data.frame.matrix(fate_table) %>% rownames_to_column("treatment"),
           "propagule_fate_counts.csv")

## Pearson chi-square; several Control cells are small, so a Monte Carlo
## p-value is given as a check.
print(chisq.test(fate_table))
set.seed(SEED_CHISQ)
print(chisq.test(fate_table, simulate.p.value = TRUE, B = 10000))

fate_plot_data <- fate_data %>%
  count(treatment, fate) %>%
  group_by(treatment) %>%
  mutate(prop = n / sum(n)) %>%
  ungroup()

p_fate <- ggplot(fate_plot_data, aes(x = treatment, y = prop, fill = fate)) +
  geom_col(colour = "black", width = 0.6, linewidth = 0.3) +
  scale_fill_manual(values = c("Survived"         = "grey35",
                               "Germinated, died" = "grey65",
                               "Never germinated" = "grey85")) +
  scale_y_continuous(labels = percent_format(accuracy = 1), limits = c(0, 1),
                     expand = expansion(mult = c(0, 0.01))) +
  labs(x = NULL, y = "Proportion of propagules", fill = NULL) +
  theme_classic(base_size = 12) +
  theme(legend.position = "right")

save_tiff(p_fate, "Figure4_Fate.tiff", 170, 110)


################################################################################
## 7. GROWTH TRAJECTORIES: MIXED MODELS (SURVIVORS, CONTROL EXCLUDED)
##
## Random effects (1 | plot_id/uid): repeated measures on each individual,
## nested within its plot. Census round is the time variable (numeric).
################################################################################
section("7. GROWTH: MIXED MODELS")

## Height: LMM, REML, Type III tests with Satterthwaite df -------------------
height_mixed <- lmer(height_cm ~ treatment * round_num + (1 | plot_id / uid),
                     data = growth_mod)
print(anova(height_mixed))      # Type III, Satterthwaite (lmerTest default)
summary(height_mixed)

## Growth rate (cm per census round) per treatment, and pairwise comparison
height_slopes <- emtrends(height_mixed, ~ treatment, var = "round_num")
print(height_slopes)
print(pairs(height_slopes))     # Tukey-adjusted
save_table(as.data.frame(height_slopes), "height_slopes.csv")

## Check: does re-zeroing time at each individual's own first measurement
## (tse, time since emergence) change the slopes? Because the model already
## has an individual random intercept, re-zeroing mostly shifts intercepts,
## so near-identical slopes are expected; large changes would indicate that
## late emergence (more common in OMI + Sesuvium) drives the slope result.
growth_mod <- growth_mod %>%
  group_by(uid) %>%
  mutate(tse = round_num - min(round_num)) %>%
  ungroup()

height_mixed_tse <- lmer(height_cm ~ treatment * tse + (1 | plot_id / uid),
                         data = growth_mod)
cat("\nHeight slopes using time since emergence (tse):\n")
print(emtrends(height_mixed_tse, ~ treatment, var = "tse"))
print(pairs(emtrends(height_mixed_tse, ~ treatment, var = "tse")))

## Leaf number: Poisson vs negative binomial GLMM -----------------------------
## Raw leaf counts are overdispersed, but most of that is between-individual
## and between-plot variation, which the random effects absorb. The residual
## dispersion of the Poisson GLMM and the NB comparison decide the family.
glmer_ctrl <- glmerControl(optimizer = "bobyqa", optCtrl = list(maxfun = 2e5))

m_leaf_pois <- glmer(leaf_nr ~ treatment * round_num_c + (1 | plot_id / uid),
                     data = growth_mod, family = poisson, control = glmer_ctrl)
## glmer.nb may warn "iteration limit reached" when theta is very large,
## i.e. when the NB has collapsed onto the Poisson. That is informative,
## not an error.
m_leaf_nb   <- glmer.nb(leaf_nr ~ treatment * round_num_c + (1 | plot_id / uid),
                        data = growth_mod, control = glmer_ctrl)

pearson_dispersion <- function(m) sum(residuals(m, type = "pearson")^2) / df.residual(m)
cat("\nLeaf model family:\n")
cat("  Poisson residual dispersion:", round(pearson_dispersion(m_leaf_pois), 3),
    "(values < 1 indicate no overdispersion)\n")
cat("  NB theta:", round(getME(m_leaf_nb, "glmer.nb.theta"), 1),
    "(very large theta = equivalent to Poisson)\n")
print(anova(m_leaf_pois, m_leaf_nb))

## Poisson is retained: no residual overdispersion and the NB does not
## improve fit (see LRT above).
leaf_mixed <- m_leaf_pois
summary(leaf_mixed)

## Likelihood ratio tests for treatment and treatment x time
leaf_no_int   <- update(leaf_mixed, . ~ . - treatment:round_num_c)
leaf_no_treat <- update(leaf_no_int, . ~ . - treatment)
cat("\nLeaf: treatment main effect (LRT):\n");     print(anova(leaf_no_treat, leaf_no_int))
cat("\nLeaf: treatment x time interaction (LRT):\n"); print(anova(leaf_no_int, leaf_mixed))

leaf_slopes <- emtrends(leaf_mixed, ~ treatment, var = "round_num_c")  # log scale
print(leaf_slopes)
print(pairs(leaf_slopes))


################################################################################
## 8. SUPPLEMENTARY ANALYSIS: IS THE GROWTH TRAJECTORY SEASONAL?
##
## Plant age and calendar round are almost perfectly correlated (most
## individuals emerged in the first two censuses), so a single model cannot
## separate them. Instead, within-individual height increments between
## consecutive censuses are related to monthly rainfall, and age is tested
## after adjusting for census and plant size.
## Not reported in the paper; kept as a supplementary check.
################################################################################
section("8. SEASONALITY OF GROWTH INCREMENTS (supplementary)")

increments <- growth_mod %>%
  arrange(uid, round_num) %>%
  group_by(uid) %>%
  mutate(step       = tse - lag(tse),
         incr       = height_cm - lag(height_cm),
         from_age   = lag(tse),
         from_round = lag(round_num),
         h_prev     = lag(height_cm)) %>%
  ungroup() %>%
  filter(step == 1)            # consecutive censuses only

cat("cor(age, calendar round) =", round(cor(growth_mod$tse, growth_mod$round_num), 3), "\n")
cat("\nMean height increment by age (censuses since emergence):\n")
print(as.data.frame(increments %>% group_by(from_age) %>%
                      summarise(n = n(), mean_incr = round(mean(incr), 3),
                                se = round(sd(incr) / sqrt(n()), 3), .groups = "drop")))

## Monthly rainfall from the daily record (layout described in Section 15)
read_monthly_precip <- function(file) {
  pr_raw  <- read_excel(file, sheet = "precipitationdata", col_names = TRUE)
  day_col <- names(pr_raw)[1]
  pr_raw %>%
    filter(!is.na(suppressWarnings(as.numeric(.data[[day_col]])))) %>%
    pivot_longer(-all_of(day_col), names_to = "month_col", values_to = "mm") %>%
    mutate(month = as.Date(as.numeric(month_col), origin = "1899-12-30"),
           day   = as.integer(.data[[day_col]]),
           mm    = suppressWarnings(as.numeric(mm))) %>%
    filter(!is.na(month), day <= days_in_month(month), !is.na(mm)) %>%
    group_by(month) %>%
    summarise(precip_mm = sum(mm), .groups = "drop") %>%
    arrange(month)
}
monthly_precip <- read_monthly_precip(DATA_FILE)

## Rainfall in the calendar month of the census that closes each interval
increments <- increments %>%
  mutate(month = floor_date(round_date, "month")) %>%
  left_join(monthly_precip, by = "month")
if (any(is.na(increments$precip_mm))) warning("Some census months have no rainfall data.")

cat("\nincrement ~ age + rainfall:\n")
print(summary(lm(incr ~ from_age + precip_mm, data = increments))$coefficients)

## Sequential (Type I) SS: age is entered last, so it is tested after
## census (and plant size) have been accounted for.
cat("\nincrement ~ census + age (age tested last):\n")
print(anova(lm(incr ~ factor(from_round) + from_age, data = increments)))
cat("\nincrement ~ census + previous height + age (age tested last):\n")
print(anova(lm(incr ~ factor(from_round) + h_prev + from_age, data = increments)))


################################################################################
## 9. CUMULATIVE GROWTH (FIRST TO FINAL CENSUS)  -> FIGURE 5C-D
##
## Delta = value at final census - value at first census, for individuals
## measured at BOTH. Individuals emerging after census 1 are therefore
## excluded by design. One further individual is excluded (DELTA_EXCLUDE,
## Section 0).
################################################################################
section("9. CUMULATIVE GROWTH")

first_r <- min(data_clean$round_num)
final_r <- max(data_clean$round_num)

delta_dat <- growth_mod %>%
  filter(round_num %in% c(first_r, final_r)) %>%
  arrange(uid, round_num) %>%
  group_by(uid, treatment) %>%
  filter(n() == 2) %>%
  summarise(delta_height = last(height_cm) - first(height_cm),
            delta_leaf   = last(leaf_nr)   - first(leaf_nr),
            .groups = "drop")

cat("Excluded from delta analysis:\n")
print(delta_dat %>% filter(uid %in% DELTA_EXCLUDE))
delta_dat <- delta_dat %>% filter(!uid %in% DELTA_EXCLUDE)

cat("\nn per treatment:\n");  print(count(delta_dat, treatment))
cat("Individuals with negative delta leaf:", sum(delta_dat$delta_leaf < 0), "\n")
print(delta_dat %>% group_by(treatment) %>%
        summarise(mean_dheight = mean(delta_height), mean_dleaf = mean(delta_leaf)))

m_dheight <- lm(delta_height ~ treatment, data = delta_dat)
m_dleaf   <- lm(delta_leaf   ~ treatment, data = delta_dat)
print(anova(m_dheight)); print(pairs(emmeans(m_dheight, ~ treatment), adjust = "tukey"))
print(anova(m_dleaf));   print(pairs(emmeans(m_dleaf,   ~ treatment), adjust = "tukey"))


################################################################################
## 10. FIGURE 5: GROWTH TRAJECTORIES (A-B) AND CUMULATIVE CHANGE (C-D)
################################################################################
section("10. FIGURE 5")

traj_summary <- function(var) {
  growth_surv %>%
    group_by(round_num, round_lab, treatment) %>%
    summarise(n = n(), mean = mean(.data[[var]]),
              se = sd(.data[[var]]) / sqrt(n()), .groups = "drop")
}
height_summary <- traj_summary("height_cm")
leaf_summary   <- traj_summary("leaf_nr")
x_breaks <- distinct(height_summary, round_num, round_lab) %>% arrange(round_num)

## Control is drawn without an SE ribbon (n = 1-2 individuals).
traj_plot <- function(d, ylab) {
  ggplot(d, aes(round_num, mean, colour = treatment, fill = treatment,
                linetype = treatment, group = treatment)) +
    geom_ribbon(data = filter(d, treatment != "Control"),
                aes(ymin = mean - se, ymax = mean + se), alpha = 0.15, colour = NA) +
    geom_line(linewidth = 0.7) +
    geom_point(size = 1.6) +
    scale_colour_manual(values = treat_cols) +
    scale_fill_manual(values = treat_cols, guide = "none") +
    scale_linetype_manual(values = treat_lty, guide = "none") +
    scale_x_continuous(breaks = x_breaks$round_num, labels = x_breaks$round_lab) +
    expand_limits(y = 0) +
    labs(x = NULL, y = ylab) +
    theme_classic(base_size = 12) +
    theme(axis.text.x = element_text(angle = 45, hjust = 1),
          legend.position = "bottom", legend.title = element_blank()) +
    guides(colour = guide_legend(nrow = 1))
}
p_height <- traj_plot(height_summary, "Height (cm)")
p_leaf   <- traj_plot(leaf_summary,   "Leaf number")
legend_5 <- cowplot::get_legend(p_leaf)

delta_plot <- function(var, ylab) {
  ggplot(delta_dat, aes(treatment, .data[[var]], fill = treatment, colour = treatment)) +
    geom_violin(alpha = 0.18, linewidth = 0.2) +
    geom_jitter(width = 0.08, size = 1.2, alpha = 0.45, colour = "black") +
    stat_summary(fun = mean, geom = "point", size = 2.6, colour = "black") +
    stat_summary(fun.data = mean_cl_normal, geom = "errorbar",   # mean +/- 95% CI
                 width = 0.15, linewidth = 0.6, colour = "black") +
    geom_hline(yintercept = 0, linetype = 2, linewidth = 0.4) +
    scale_fill_manual(values = treat_cols) +
    scale_colour_manual(values = treat_cols) +
    labs(x = NULL, y = ylab) +
    theme_classic(base_size = 12) +
    theme(legend.position = "none")
}
p_dheight <- delta_plot("delta_height", expression(Delta ~ "Height (cm)"))
p_dleaf   <- delta_plot("delta_leaf",   expression(Delta ~ "Leaf number"))

fig5 <- plot_grid(
  plot_grid(p_height + theme(legend.position = "none"),
            p_leaf   + theme(legend.position = "none"),
            nrow = 1, labels = c("A", "B"), label_size = 11, align = "hv"),
  plot_grid(p_dheight, p_dleaf,
            nrow = 1, labels = c("C", "D"), label_size = 11, align = "hv"),
  legend_5, ncol = 1, rel_heights = c(1, 1, 0.12))

save_tiff(fig5, "Figure5_Growth_4panel.tiff", 200, 160)


################################################################################
## 11. FINAL-CENSUS SIZE AND SURVIVOR DENSITY (SURVIVORS ONLY)
################################################################################
section("11. FINAL-CENSUS COMPARISONS")

final_surv <- final_dat %>%
  filter(survival == 1, !is.na(height_cm), !is.na(leaf_nr)) %>%
  mutate(treatment = droplevels(treatment))

print(final_surv %>% group_by(treatment) %>%
        summarise(n = n(),
                  mean_height = mean(height_cm), se_height = sd(height_cm) / sqrt(n()),
                  mean_leaf   = mean(leaf_nr),   se_leaf   = sd(leaf_nr)   / sqrt(n())))

final_height_model <- lm(height_cm ~ treatment, data = final_surv)
final_leaf_model   <- lm(leaf_nr   ~ treatment, data = final_surv)
print(anova(final_height_model)); print(emmeans(final_height_model, pairwise ~ treatment))
print(anova(final_leaf_model));   print(emmeans(final_leaf_model,   pairwise ~ treatment))

## Survivors per plot (40 plots per treatment)
print(final_dat %>% filter(treatment != "Control") %>% group_by(treatment) %>%
        summarise(n_survivors = sum(survival), mean_per_plot = n_survivors / 40))

## Could crowding explain the smaller final size in OMI + Sesuvium?
## Plot-level survivor count vs plot-mean height, plots with >= 1 survivor.
plot_density <- final_surv %>%
  group_by(treatment, plot_id) %>%
  summarise(n_survivors = n(), mean_height = mean(height_cm), .groups = "drop")

cat("\nDensity vs height, all facilitation treatments:\n")
print(cor.test(plot_density$n_survivors, plot_density$mean_height))
print(cor.test(plot_density$n_survivors, plot_density$mean_height,
               method = "spearman", exact = FALSE))
pd_comb <- filter(plot_density, treatment == "OMI + Sesuvium")
cat("\nDensity vs height, OMI + Sesuvium only:\n")
print(cor.test(pd_comb$n_survivors, pd_comb$mean_height))
print(cor.test(pd_comb$n_survivors, pd_comb$mean_height,
               method = "spearman", exact = FALSE))


################################################################################
## 12. PNEUMATOPHORES AND BRANCHING
################################################################################
section("12. PNEUMATOPHORES AND BRANCHING")

cat("Pneumatophore records over all censuses (live individuals):\n")
print(table(data_clean$pneumatophore_clean[data_clean$survival == 1], useNA = "ifany"))
## No pneumatophore was recorded on any individual at any census.

branching_final <- final_dat %>%
  filter(survival == 1, !is.na(branching)) %>%
  mutate(treatment = droplevels(treatment),
         branched  = factor(if_else(branching >= 1, "Branched", "Not branched")))

print(branching_final %>% group_by(treatment) %>%
        summarise(n = n(), n_branched = sum(branching >= 1),
                  pct_branched = 100 * n_branched / n,
                  mean_branches = mean(branching),
                  se_branches = sd(branching) / sqrt(n)))

branching_table <- table(branching_final$treatment, branching_final$branched)
print(branching_table)
print(chisq.test(branching_table))


################################################################################
## 13. EMERGENCE TIMING  -> FIGURE S3
##
## First emergence = first census at which an individual was recorded alive.
## Primary test: Kruskal-Wallis on census number across OMI, Sesuvium and
## OMI + Sesuvium, with BH-adjusted pairwise Wilcoxon tests. The pooled
## single-vs-combined Wilcoxon and the bucketed chi-square are secondary.
################################################################################
section("13. EMERGENCE TIMING")

emergence <- data_clean %>%
  filter(survival == 1) %>%
  group_by(uid, treatment) %>%
  slice_min(round_num, n = 1, with_ties = FALSE) %>%
  ungroup() %>%
  dplyr::select(uid, treatment, round_num, round_lab)

cat("Individuals ever recorded alive:", nrow(emergence), "of",
    n_distinct(data_clean$uid), "\n")
print(table(factor(emergence$round_lab,
                   levels = unique(emergence$round_lab[order(emergence$round_num)])),
            emergence$treatment))

emerg3 <- emergence %>%
  filter(treatment != "Control") %>%
  mutate(treatment = droplevels(treatment),
         group  = if_else(treatment == "OMI + Sesuvium", "Combined", "Single"),
         bucket = case_when(round_num == 1 ~ "Census 1",
                            round_num == 2 ~ "Census 2",
                            TRUE           ~ "Census 3+"))

print(kruskal.test(round_num ~ treatment, data = emerg3))
print(pairwise.wilcox.test(emerg3$round_num, emerg3$treatment, p.adjust.method = "BH"))
print(wilcox.test(round_num ~ group, data = emerg3))

emerg_tab <- table(emerg3$group, emerg3$bucket)
print(emerg_tab)
emerg_chi <- chisq.test(emerg_tab)
print(emerg_chi); print(round(emerg_chi$expected, 1))

cat("\nShare of OMI + Sesuvium emergers first seen after census 2:",
    round(100 * mean(emerg3$round_num[emerg3$group == "Combined"] > 2), 1), "%\n")

## Figure S3: rounds with no new emergence in any treatment are not shown.
emergence_counts <- emergence %>%
  count(treatment, round_num, round_lab) %>%
  complete(treatment, nesting(round_num, round_lab), fill = list(n = 0)) %>%
  mutate(round_lab = factor(round_lab, levels = unique(round_lab[order(round_num)])))

p_emergence <- ggplot(emergence_counts, aes(round_lab, n, fill = treatment)) +
  geom_col(position = position_dodge(width = 0.7), colour = "black",
           linewidth = 0.3, width = 0.7) +
  geom_text(aes(label = ifelse(n > 0, n, ""), group = treatment),
            position = position_dodge(width = 0.7), vjust = -0.4, size = 2.8) +
  scale_fill_manual(values = treat_cols, labels = treat_labels) +
  scale_y_continuous(expand = expansion(mult = c(0, 0.12)),
                     breaks = pretty_breaks(n = 6)) +
  labs(x = "First census recorded alive", y = "Number of individuals", fill = NULL) +
  theme_classic(base_size = 12) +
  theme(axis.text.x = element_text(angle = 45, hjust = 1),
        legend.position = "bottom")

save_tiff(p_emergence, "FigureS3_EmergenceTiming.tiff", 170, 110)


################################################################################
## 14. COHORT-LEVEL GROWTH (DEAD = 0)  -> FIGURE S6
##
## Every planted propagule is included at every census, with dead
## individuals scored as 0. Live individuals without a measurable height
## ("*") are left out of the height mean for that census.
## This combines survival and growth into one "yield per propagule planted".
################################################################################
section("14. COHORT-LEVEL GROWTH")

cohort_summary <- data_clean %>%
  mutate(height_cohort = if_else(survival == 1, height_cm, 0),
         leaf_cohort   = if_else(survival == 1, leaf_nr,   0),
         round_lab     = factor(round_lab, levels = unique(round_lab[order(round_num)]))) %>%
  group_by(round_num, round_lab, treatment) %>%
  summarise(across(c(height_cohort, leaf_cohort),
                   list(mean = ~ mean(.x, na.rm = TRUE),
                        se   = ~ sd(.x, na.rm = TRUE) / sqrt(sum(!is.na(.x))))),
            .groups = "drop")

cohort_plot <- function(var, ylab) {
  ggplot(cohort_summary, aes(round_lab, .data[[paste0(var, "_mean")]],
                             colour = treatment, fill = treatment, group = treatment)) +
    geom_ribbon(aes(ymin = .data[[paste0(var, "_mean")]] - .data[[paste0(var, "_se")]],
                    ymax = .data[[paste0(var, "_mean")]] + .data[[paste0(var, "_se")]]),
                alpha = 0.18, colour = NA) +
    geom_line(linewidth = 0.7) +
    geom_point(size = 2.2) +
    scale_colour_manual(values = treat_cols, labels = treat_labels) +
    scale_fill_manual(values = treat_cols, labels = treat_labels) +
    scale_x_discrete(guide = guide_axis(angle = 45)) +
    labs(x = NULL, y = ylab, colour = NULL, fill = NULL) +
    theme_classic(base_size = 11) +
    theme(legend.position = "bottom")
}
p_h_coh <- cohort_plot("height_cohort", "Height (cm)")
p_l_coh <- cohort_plot("leaf_cohort",   "Leaf number")

fig_s6 <- plot_grid(
  plot_grid(p_h_coh + theme(legend.position = "none"),
            p_l_coh + theme(legend.position = "none"),
            nrow = 1, labels = c("A", "B"), label_size = 11, align = "hv"),
  cowplot::get_legend(p_h_coh), ncol = 1, rel_heights = c(1, 0.12))

save_tiff(fig_s6, "FigureS6_CohortGrowth.tiff", 170, 110)


################################################################################
## 15. PRECIPITATION  -> FIGURE S1
##
## Sheet "precipitationdata": first column = day of month (1-31); each further
## column = one month, with the month stored as an Excel date serial in the
## header. Non-numeric rows (totals, notes) are dropped, as are impossible
## days (e.g. 31 June). Daily values are summed to monthly totals
## (read_monthly_precip(), Section 8).
################################################################################
section("15. PRECIPITATION")

print(as.data.frame(monthly_precip))

precip_plot_data <- monthly_precip %>%
  mutate(label = factor(format(month, "%b %y"), levels = format(month, "%b %y")),
         pos   = row_number())
month_pos <- function(d) precip_plot_data$pos[precip_plot_data$month == floor_date(d, "month")]

mon_start <- month_pos(MONITORING_START)
mon_end   <- month_pos(FINAL_CENSUS)
ymax      <- max(precip_plot_data$precip_mm)

p_precip <- ggplot(precip_plot_data, aes(pos, precip_mm)) +
  annotate("rect", xmin = mon_start - 0.5, xmax = mon_end + 0.5,
           ymin = 0, ymax = Inf, fill = "grey90", alpha = 0.6) +
  geom_col(fill = "steelblue", colour = "white", width = 0.7) +
  geom_vline(xintercept = c(month_pos(COHORT1_PLANTED), month_pos(COHORT2_PLANTED)),
             linetype = "dashed", colour = "darkred", linewidth = 0.5) +
  annotate("text", x = month_pos(COHORT1_PLANTED) - 0.15, y = ymax * 1.18,
           label = "Cohort 1\nplanted", size = 3, colour = "darkred", hjust = 1) +
  annotate("text", x = month_pos(COHORT2_PLANTED) + 0.15, y = ymax * 1.18,
           label = "Cohort 2\nplanted", size = 3, colour = "darkred", hjust = 0) +
  annotate("text", x = (mon_start + mon_end) / 2, y = ymax * 1.05,
           label = "Monitoring period", size = 3.5, colour = "grey40") +
  scale_x_continuous(breaks = precip_plot_data$pos, labels = precip_plot_data$label) +
  scale_y_continuous(expand = c(0, 0), limits = c(0, ymax * 1.3)) +
  labs(x = NULL, y = "Monthly precipitation (mm)") +
  theme_classic(base_size = 11) +
  theme(axis.text.x = element_text(angle = 45, hjust = 1, size = 9),
        panel.grid.major.y = element_line(colour = "grey90", linewidth = 0.3))

save_tiff(p_precip, "FigureS1_Precipitation.tiff", 170, 100)


################################################################################
## 16. TIDAL PREDICTIONS  -> FIGURE S2
##
## NOAA CO-OPS high/low tide predictions for Station 9684403 (Puntarenas),
## downloaded as monthly CSV files (columns: Date Time, Prediction, Type).
## The figure spans first planting to the final census; the script reports
## the period covered by the files and any gaps longer than one day.
################################################################################
if (RUN_TIDES) {
  section("16. TIDAL PREDICTIONS")

  tide_files <- list.files(TIDE_DIR, pattern = "^CO-OPS__9684403__pr.*\\.csv$",
                           full.names = TRUE)
  if (!length(tide_files)) stop("No NOAA tide files found in ", TIDE_DIR)

  tide_start <- as.POSIXct(paste(floor_date(COHORT1_PLANTED, "month"), "00:00"), tz = "UTC")
  tide_end   <- as.POSIXct(paste(FINAL_CENSUS, "23:59"), tz = "UTC")

  tides <- map_dfr(tide_files, read_csv, show_col_types = FALSE,
                   col_types = cols(.default = col_character())) %>%
    rename_with(trimws) %>%                         # NOAA headers carry spaces
    transmute(datetime = ymd_hm(trimws(`Date Time`), tz = "UTC"),
              height   = as.numeric(Prediction),
              type     = trimws(Type)) %>%
    filter(!is.na(datetime)) %>%
    distinct(datetime, .keep_all = TRUE) %>%       # overlap at file edges
    arrange(datetime) %>%
    filter(datetime >= tide_start, datetime <= tide_end)

  cat("Tide records:", nrow(tides), "from", format(min(tides$datetime)),
      "to", format(max(tides$datetime)), "\n")
  gaps <- tides %>% mutate(gap_h = as.numeric(difftime(datetime, lag(datetime), units = "hours"))) %>%
    filter(gap_h > 24)
  if (nrow(gaps)) {
    cat("Gaps > 24 h in the tide record (missing download days):\n")
    print(gaps %>% transmute(gap_ends = datetime, hours = round(gap_h, 1)))
  }
  if (max(tides$datetime) < tide_end - 2 * 86400) {
    warning("Tide files end on ", as.Date(max(tides$datetime)),
            " but monitoring ends on ", FINAL_CENSUS,
            ". Download the missing months from NOAA before final export.")
  }

  key_dates <- tibble(
    date  = as.POSIXct(c(COHORT1_PLANTED, COHORT2_PLANTED, MONITORING_START, FINAL_CENSUS)),
    label = c("Cohort 1\nplanted", "Cohort 2\nplanted", "Monitoring\nbegins", "Monitoring\nends"),
    y_pos = c(4.3, 3.7, 4.3, 3.7))

  p_tidal <- ggplot(tides, aes(datetime, height)) +
    annotate("rect", xmin = as.POSIXct(MONITORING_START), xmax = as.POSIXct(FINAL_CENSUS),
             ymin = -Inf, ymax = Inf, fill = "steelblue", alpha = 0.08) +
    geom_point(aes(colour = type), size = 1.2, alpha = 0.5) +
    geom_segment(data = key_dates, aes(x = date, xend = date, y = -Inf, yend = y_pos - 0.3),
                 linetype = "dashed", colour = "firebrick", linewidth = 0.5) +
    geom_text(data = key_dates, aes(x = date, y = y_pos, label = label),
              size = 2.6, colour = "firebrick", lineheight = 0.85) +
    scale_colour_manual(values = c(H = "#2166ac", L = "#92c5de"),
                        labels = c(H = "High tide", L = "Low tide"), name = NULL) +
    scale_x_datetime(date_breaks = "1 month", date_labels = "%b %Y") +
    scale_y_continuous(limits = c(-0.5, 4.6), breaks = seq(0, 3, by = 0.5)) +
    labs(x = NULL, y = "Predicted tide height (m)") +
    theme_classic(base_size = 11) +
    theme(axis.text.x = element_text(angle = 45, hjust = 1),
          legend.position = "bottom")

  save_tiff(p_tidal, "FigureS2_Tidal.tiff", 170, 100)
}


################################################################################
## 17. STUDY SITE MAP  -> FIGURE 1
##
## Main panel: Esri World Imagery (zoom 17) with the restored area outlined,
## the experimental plot and the OMI donor (reference) site.
## Inset: Esri World Street Map (zoom 8) showing location in NW Costa Rica.
## Tiles are downloaded once and cached in OUT_DIR/tile_cache.
## Accented letters and the degree sign are written as Unicode escapes
## (\u00ed, \u00e1, \u00b0) so the labels render on any system encoding.
################################################################################
if (RUN_MAP) {
  section("17. SITE MAP")
  invisible(lapply(map_packages, library, character.only = TRUE))

  tile_cache <- file.path(OUT_DIR, "tile_cache")
  dir.create(tile_cache, showWarnings = FALSE)

  sites <- tibble(
    Site = c("Experimental Plot", "Bah\u00eda Tom\u00e1s", "Reference Area"),
    Lat  = c(10.921381, 10.924389, 10.921842),
    Long = c(-85.715519, -85.719231, -85.718708))
  sites_sf <- st_as_sf(sites, coords = c("Long", "Lat"), crs = 4326)

  ## Outline of the restored former salt-works (field GPS vertices)
  study_polygon <- st_sf(geometry = st_sfc(st_polygon(list(cbind(
    c(-85.716597, -85.715625, -85.714411, -85.715444, -85.716450, -85.716597),
    c( 10.922611,  10.922536,  10.920589,  10.919314,  10.920825,  10.922611)))),
    crs = 4326))

  main_bbox  <- st_bbox(c(xmin = -85.7250, xmax = -85.7080, ymin = 10.9185, ymax = 10.9265),
                        crs = st_crs(4326))
  inset_bbox <- st_bbox(c(xmin = -86.1, xmax = -84.9, ymin = 10.2, ymax = 12.3),
                        crs = st_crs(4326))

  map_ok <- tryCatch({
    main_tiles  <- get_tiles(st_as_sfc(main_bbox),  provider = "Esri.WorldImagery",
                             zoom = 17, crop = TRUE, cachedir = tile_cache)
    inset_tiles <- get_tiles(st_as_sfc(inset_bbox), provider = "Esri.WorldStreetMap",
                             zoom = 8,  crop = TRUE, cachedir = tile_cache)
    TRUE
  }, error = function(e) {
    message("Map tiles could not be downloaded (", conditionMessage(e),
            "). Figure 1 skipped; all other outputs are unaffected.")
    FALSE
  })

  if (map_ok) {
    deg_w <- function(x, d) paste0(format(abs(x), nsmall = d), "\u00b0W")
    deg_n <- function(y, d) paste0(format(y, nsmall = d), "\u00b0N")

    main_map <- ggplot() +
      geom_spatraster_rgb(data = main_tiles) +
      geom_sf(data = study_polygon, colour = "yellow", fill = NA,
              linewidth = 0.8, linetype = "dashed") +
      geom_sf(data = filter(sites_sf, Site != "Bah\u00eda Tom\u00e1s"),
              colour = "red", fill = "red", shape = 21, size = 2.5) +
      geom_text(data = sites, aes(x = Long + 0.0005, y = Lat + 0.0002, label = Site),
                colour = "white", fontface = "bold", size = 3.2, hjust = 0) +
      annotation_scale(location = "bl", width_hint = 0.15, style = "ticks",
                       text_col = "white", line_col = "white",
                       bar_cols = c("white", "white"), text_cex = 0.8,
                       pad_x = unit(0.25, "in"), pad_y = unit(0.25, "in")) +
      annotation_north_arrow(location = "bl", which_north = "true",
                             pad_x = unit(0.15, "in"), pad_y = unit(0.55, "in"),
                             style = north_arrow_fancy_orienteering(
                               fill = c("white", "black"), line_col = "black",
                               text_col = "white")) +
      coord_sf(xlim = c(-85.725, -85.708), ylim = c(10.9185, 10.9265), expand = FALSE) +
      scale_x_continuous(breaks = seq(-85.722, -85.711, by = 0.004),
                         labels = function(x) deg_w(x, 3)) +
      scale_y_continuous(breaks = c(10.920, 10.922, 10.924, 10.926),
                         labels = function(y) deg_n(y, 3)) +
      theme_bw(base_size = 10) +
      theme(panel.grid.major = element_line(colour = "white", linewidth = 0.3,
                                            linetype = "dashed"),
            panel.grid.minor = element_blank(), axis.title = element_blank(),
            panel.border = element_rect(colour = "black", fill = NA),
            plot.margin = unit(c(0.3, 1.5, 0, 0), "cm"))

    inset_map <- ggplot() +
      geom_spatraster_rgb(data = inset_tiles) +
      annotate("rect", xmin = main_bbox["xmin"], xmax = main_bbox["xmax"],
               ymin = main_bbox["ymin"], ymax = main_bbox["ymax"],
               colour = "red", fill = NA, linewidth = 1) +
      annotate("point", x = -85.7155, y = 10.9225, colour = "red",
               shape = 23, fill = "red", size = 2) +
      annotation_scale(location = "bl", width_hint = 0.15, text_cex = 0.5,
                       height = unit(0.1, "cm")) +
      coord_sf(xlim = c(-86.10, -84.90), ylim = c(10.30, 11.80), expand = FALSE) +
      scale_x_continuous(breaks = c(-86.0, -85.5, -85.0), labels = function(x) deg_w(x, 1)) +
      scale_y_continuous(breaks = c(10.5, 11.0, 11.5),    labels = function(y) deg_n(y, 1)) +
      theme_bw(base_size = 8) +
      theme(axis.title = element_blank(),
            panel.border = element_rect(colour = "black", fill = NA, linewidth = 0.5),
            plot.background = element_rect(fill = "white", colour = "black", linewidth = 0.5))

    site_map <- ggdraw(main_map) +
      draw_plot(inset_map, x = 0.70, y = 0.58, width = 0.26, height = 0.40)

    ggsave(file.path(OUT_DIR, "Figure1_SiteMap.png"), site_map,
           width = 32, height = 18, units = "cm", dpi = 800, bg = "white")
    ggsave(file.path(OUT_DIR, "Figure1_SiteMap.pdf"), site_map,
           width = 32, height = 18, units = "cm", bg = "white")
    cat("saved: Figure1_SiteMap.png / .pdf\n")
  }
}


################################################################################
## 18. SESSION INFORMATION
################################################################################
section("18. SESSION INFORMATION")
writeLines(capture.output(sessionInfo()), file.path(OUT_DIR, "sessionInfo.txt"))
print(sessionInfo())
cat("\nRun finished:", format(Sys.time()), "\n")
sink()
close(log_con)
