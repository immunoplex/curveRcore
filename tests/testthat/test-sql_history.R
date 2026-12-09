# =============================================================================
# test-sql_history.R
#
# The hand-written migrations 002 to 017 (and the legacy keying script) moved
# here from i-spi-compute as an ordinary commit (design note, decision 35).
# They are history and the templates for data backfills; the snapshot is the
# source of the schema. This test keeps the copies byte-identical to what the
# manifest records, so a change is deliberate.
# =============================================================================

hist_dir <- function() {
  d <- system.file("sql", "history", package = "curveRcore")
  if (!nzchar(d)) d <- file.path("..", "..", "inst", "sql", "history")
  d
}

test_that("every file in inst/sql/history matches its recorded SHA-256 and size", {
  skip_if_not_installed("digest")
  d <- hist_dir()
  skip_if_not(dir.exists(d), "history directory not found")
  man <- utils::read.csv(file.path(d, "MANIFEST.csv"), stringsAsFactors = FALSE)
  expect_true(all(c("file", "sha256", "bytes", "source_repo", "source_path",
                    "source_commit", "source_commit_date") %in% names(man)))
  for (i in seq_len(nrow(man))) {
    f <- file.path(d, man$file[i])
    expect_true(file.exists(f), info = man$file[i])
    expect_identical(digest::digest(f, algo = "sha256", file = TRUE), man$sha256[i],
                     info = man$file[i])
    expect_identical(as.integer(file.size(f)), as.integer(man$bytes[i]), info = man$file[i])
  }
})

test_that("the manifest lists every file and only files that exist", {
  d <- hist_dir()
  skip_if_not(dir.exists(d), "history directory not found")
  man <- utils::read.csv(file.path(d, "MANIFEST.csv"), stringsAsFactors = FALSE)
  on_disk <- setdiff(list.files(d, recursive = TRUE), "MANIFEST.csv")
  expect_setequal(on_disk, man$file)
  expect_false(anyDuplicated(man$file) > 0)
})

test_that("every manifest row records a 40-character source commit", {
  d <- hist_dir()
  skip_if_not(dir.exists(d), "history directory not found")
  man <- utils::read.csv(file.path(d, "MANIFEST.csv"), stringsAsFactors = FALSE)
  expect_true(all(grepl("^[0-9a-f]{40}$", man$source_commit)))
})

test_that("the numbered migrations are 002 to 017 with no gap", {
  d <- hist_dir()
  skip_if_not(dir.exists(d), "history directory not found")
  nums <- substr(list.files(d, pattern = "^[0-9]{3}_.*[.]sql$"), 1, 3)
  expect_identical(nums, sprintf("%03d", 2:17))
})
