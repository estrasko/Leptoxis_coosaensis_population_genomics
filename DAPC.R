### DAPC Plotting ###

setwd("C:/R Folder")

data <- read.genepop(file = "populations.snps.gen")

# ─── 2a. Choose number of PCs to retain sensibly ────────────────────────────
# Avoid overfitting: don't blindly retain a huge number of PCs relative to
# sample size. Run a first pass to see eigenvalues, then confirm with
# optim.a.score() before finalizing.
groups2 <- find.clusters(data, max.n.clust = 25)
# When prompted:
#   - "Choose the number of PCs to retain": pick a modest number based on the
#     eigenvalue elbow (e.g. the point where successive eigenvalues plateau),
#     NOT the maximum available
#   - "Choose the number of clusters": use prior knowledge (e.g. 4 known
#     sampling localities) or where BIC/K-stat levels off

dapc2 <- dapc(data, groups2$grp)
# When prompted, retain PCs/discriminant functions similarly conservatively

# Check how many PCs were actually retained and whether that's reasonable
# for overfitting risk:
optim.a.score(dapc2)

# ─── 2b. Verify cluster-to-population correspondence (don't assume order!) ──
grp_df <- data.frame(Sample_ID = names(groups2$grp), Cluster = groups2$grp) %>%
  left_join(pop_map, by = "Sample_ID")

crosstab <- table(grp_df$Population, grp_df$Cluster)
print(crosstab)

# Derive the cluster -> population label mapping automatically from the
# crosstab, instead of hand-typing a labels= vector (which is easy to get
# wrong/out of order).
cluster_to_pop <- grp_df %>%
  count(Cluster, Population) %>%
  group_by(Cluster) %>%
  slice_max(n, n = 1) %>%
  ungroup() %>%
  arrange(Cluster)

label_vec <- setNames(as.character(cluster_to_pop$Population),
                      cluster_to_pop$Cluster)
print(label_vec)  # sanity check against crosstab above

# ─── 2c. Build tidy dataframe of DF1 + DF2 + verified cluster labels ────────
scores <- as.data.frame(dapc2$ind.coord[, 1:2])
colnames(scores) <- c("DF1", "DF2")
scores$Population <- factor(label_vec[as.character(groups2$grp)],
                            levels = pop_levels)

# Variance proportions for axis captions
# (dapc2$eig holds the DA eigenvalues -- dapc2$var does not exist, which is
# why this previously showed up as "NA%" / a bogus "100.00%")
prop <- round(100 * dapc2$eig / sum(dapc2$eig), 2)

# ─── 2d. Main scatterplot (same palette as ADMIXTURE plot) ──────────────────
p_scatter <- ggplot(scores, aes(DF1, DF2, colour = Population)) +
  geom_vline(xintercept = 0, linewidth = .7) +
  geom_hline(yintercept = 0, linewidth = .7) +
  geom_point(size = 3.5, alpha = .9) +
  scale_colour_manual(values = pop_colors) +
  labs(x = sprintf("DF1 (%.2f%%)", prop[1]),
       y = sprintf("DF2 (%.2f%%)", prop[2])) +
  coord_equal() +
  theme_minimal(base_size = 14) +
  theme(
    panel.grid             = element_blank(),
    axis.title             = element_text(face = "bold"),
    axis.line              = element_blank(),
    legend.position        = "none",
    legend.position.inside = c(0.13, 0.83),
    legend.justification   = c("left", "top"),
    legend.title           = element_text(size = 14),
    legend.background      = element_blank()
  ) +
  guides(colour = guide_legend(title = "Population"))

# ─── 2e. Inset barplot of DA eigenvalues ────────────────────────────────────
eig_df <- data.frame(axis  = factor(seq_along(dapc2$eig)),
                     value = dapc2$eig)

p_eig <- ggplot(eig_df, aes(axis, value)) +
  geom_bar(stat = "identity", width = .8, fill = "grey30") +
  labs(y = "DA eigenvalues", x = NULL) +
  theme_minimal(base_size = 9) +
  theme(panel.grid      = element_blank(),
        axis.text.x     = element_blank(),
        axis.ticks.x    = element_blank(),
        axis.title.y    = element_text(size = 9, hjust = .5),
        plot.background = element_rect(colour = "black", linewidth = .7))

# ─── 2f. Stitch scatter + inset ──────────────────────────────────────────────
dapc_final <- ggdraw(p_scatter) +
  draw_plot(p_eig, x = 0.05, y = 0.05, width = 0.25, height = 0.25)

print(dapc_final)

ggsave("dapc_plot_matched_colors.png", plot = dapc_final,
       width = 8, height = 7, dpi = 300)
