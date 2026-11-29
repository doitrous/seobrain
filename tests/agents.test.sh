#!/usr/bin/env bash
# Structural checks on agent files: frontmatter, model pin, required sections. Run: bash tests/agents.test.sh
set -euo pipefail
cd "$(dirname "$0")/.."
for a in topic-scout researcher writer auditor localizer fixer; do
  f=.claude/agents/$a.md
  [ -f "$f" ] || { echo "FAIL: $f missing"; exit 1; }
  head -1 "$f" | grep -q '^---$' || { echo "FAIL: $f no frontmatter"; exit 1; }
  grep -q "^name: $a$" "$f" || { echo "FAIL: $f name"; exit 1; }
  grep -q '^model: sonnet$' "$f" || { echo "FAIL: $f model pin"; exit 1; }
  grep -q 'seo-rules.md' "$f" || { echo "FAIL: $f must reference seo-rules.md"; exit 1; }
  grep -q 'RESULT: ok' "$f" && grep -q 'RESULT: fail' "$f" || { echo "FAIL: $f result contract"; exit 1; }
done
for s in 'hub.sh republish' 'hub.sh articles' 'hub.sh article ' 'hub.sh serp' 'original.json' 'audit_failed' 'publish_blocked' 'Link policy' 'live: true' 'resolves' 'dismissedOpportunityIds'; do
  grep -qF -- "$s" .claude/agents/fixer.md || { echo "FAIL: fixer must mention '$s'"; exit 1; }
done
grep -q 'scripts/suggest.sh' .claude/agents/topic-scout.md || { echo "FAIL: scout must use suggest.sh"; exit 1; }
grep -q 'hub.sh step' .claude/agents/researcher.md || { echo "FAIL: researcher must post step"; exit 1; }
grep -q 'hub.sh audit' .claude/agents/auditor.md || { echo "FAIL: auditor must call hub audit"; exit 1; }
grep -q 'hub.sh article' .claude/agents/localizer.md || { echo "FAIL: localizer must post article"; exit 1; }
grep -q 'introduction' .claude/agents/writer.md || { echo "FAIL: writer must produce introduction"; exit 1; }
grep -q 'secondaryKeywords' .claude/agents/writer.md || { echo "FAIL: writer must produce secondaryKeywords"; exit 1; }
grep -q 'searchIntent' .claude/agents/writer.md || { echo "FAIL: writer must produce searchIntent"; exit 1; }
grep -q 'references' .claude/agents/writer.md || { echo "FAIL: writer must produce references"; exit 1; }
grep -qF '"sections"' .claude/agents/writer.md || { echo "FAIL: writer must emit sections in the draft"; exit 1; }
grep -qF 'MODE=refresh' .claude/skills/weekly-run/SKILL.md || { echo "FAIL: refresh jobs must be dispatched with MODE=refresh"; exit 1; }
grep -qF '`refresh`' .claude/agents/writer.md || { echo "FAIL: writer must have a refresh procedure"; exit 1; }
grep -qF 'hub.sh articles' .claude/agents/writer.md || { echo "FAIL: writer refresh must fetch the published article"; exit 1; }
grep -qF 'articles)' scripts/hub.sh || { echo "FAIL: hub.sh must expose the articles command"; exit 1; }
grep -qF 'checklist_gap' .claude/agents/writer.md || { echo "FAIL: writer revise must handle checklist_gap"; exit 1; }
grep -qF 'Take `sections` from the source row' .claude/agents/localizer.md || { echo "FAIL: localizer must take sections from the approved source row"; exit 1; }
! grep -rq sectionsOmitted seo-rules.md .claude || { echo "FAIL: sectionsOmitted is gone; sections comes from the writer"; exit 1; }
grep -q 'hub.sh step <JOB_ID> checklist' .claude/agents/auditor.md || { echo "FAIL: auditor must post the checklist step"; exit 1; }
grep -q 'checklist_gap' .claude/agents/auditor.md || { echo "FAIL: auditor must define checklist_gap"; exit 1; }
grep -qF 'checklist: posted' .claude/agents/auditor.md || { echo "FAIL: auditor RESULT must report checklist: posted"; exit 1; }
for k in publication_dates translation_status doctor_approval seo_approval publication_approval; do
  grep -qF "$k" .claude/agents/auditor.md || { echo "FAIL: auditor must name pipeline-evidenced item $k"; exit 1; }
done
grep -q 'readiness' .claude/agents/auditor.md || { echo "FAIL: auditor must report readiness"; exit 1; }
grep -q 'introduction' .claude/agents/localizer.md || { echo "FAIL: localizer must translate introduction"; exit 1; }
grep -q 'sections' .claude/agents/localizer.md || { echo "FAIL: localizer must re-point sections"; exit 1; }
grep -q 'primaryKeyword' .claude/agents/topic-scout.md || { echo "FAIL: scout must avoid primaryKeyword collisions"; exit 1; }
grep -qF 'contentKind' seo-rules.md || { echo "FAIL: seo-rules must gate medical rules on contentKind"; exit 1; }
grep -qF 'Arabic: 39–70' seo-rules.md || { echo "FAIL: seo-rules Arabic meta title floor must be 39"; exit 1; }
grep -qF 'hub.sh articles' seo-rules.md || { echo "FAIL: seo-rules refresh must name hub.sh articles"; exit 1; }
for k in named_author education_not_diagnosis no_guarantees publication_approval; do
  grep -qF "$k" seo-rules.md || { echo "FAIL: seo-rules must list checklist item $k"; exit 1; }
done
for k in who_may_benefit who_may_not_be_suitable risks_limitations when_to_seek_help; do
  grep -qF "$k" seo-rules.md || { echo "FAIL: seo-rules must list safety section $k"; exit 1; }
done
# contract 1.9.0: pinned brief slugs
grep -qF '"hubRole"?, "slug"?' seo-rules.md || { echo "FAIL: seo-rules topic.json contract must add optional slug alongside hubRole"; exit 1; }
grep -qF 'slug_pinned' seo-rules.md || { echo "FAIL: seo-rules must document the hub 400 slug_pinned rejection"; exit 1; }
grep -qF 'topic.json.slug' seo-rules.md || { echo "FAIL: seo-rules must tell the writer to use topic.json.slug verbatim"; exit 1; }
grep -qF 'topic.slug' .claude/agents/writer.md || { echo "FAIL: writer must check topic.slug"; exit 1; }
# forced topics + refine mode ("dead" brain features the hub already feeds)
grep -qF '`refine`' .claude/agents/writer.md || { echo "FAIL: writer must have a refine procedure"; exit 1; }
grep -qF 'topic.json.brief' .claude/agents/writer.md || { echo "FAIL: writer refine must read topic.json.brief"; exit 1; }
grep -qF 'MODE=refine' .claude/skills/weekly-run/SKILL.md || { echo "FAIL: refine jobs must be dispatched with MODE=refine"; exit 1; }
grep -qF 'forcedTopics' .claude/skills/weekly-run/SKILL.md || { echo "FAIL: skill must create a job for every forcedTopics entry"; exit 1; }
grep -qF 'forcedTopics' seo-rules.md || { echo "FAIL: seo-rules must document forcedTopics"; exit 1; }
grep -qF '"brief"?' seo-rules.md || { echo "FAIL: seo-rules topic.json contract must add optional brief"; exit 1; }
grep -qF '## Link policy' seo-rules.md || { echo "FAIL: seo-rules must carry the research/government link policy"; exit 1; }
grep -qF 'competitorLinks' .claude/agents/writer.md || { echo "FAIL: writer must record competitorLinks"; exit 1; }
grep -qF 'disallowed_link' .claude/agents/auditor.md || { echo "FAIL: auditor must flag disallowed links"; exit 1; }
grep -qF '## Localization' seo-rules.md || { echo "FAIL: seo-rules must carry the Localization rules"; exit 1; }
grep -qF 'locale_near_duplicate' seo-rules.md || { echo "FAIL: seo-rules must name locale_near_duplicate"; exit 1; }
grep -qF 'sourceLocale' .claude/agents/writer.md || { echo "FAIL: writer must write only the source locale"; exit 1; }
grep -qF 'LOCALE' .claude/agents/localizer.md || { echo "FAIL: localizer must take a LOCALE"; exit 1; }
grep -qF 'WebSearch' .claude/agents/localizer.md || { echo "FAIL: localizer must research local facts"; exit 1; }
grep -qF -- '--translate-only' .claude/skills/weekly-run/SKILL.md || { echo "FAIL: weekly-run must support --translate-only"; exit 1; }
grep -qF 'LOCALIZE_DAILY_MAX' .claude/skills/weekly-run/SKILL.md || { echo "FAIL: weekly-run must cap daily localizations"; exit 1; }
grep -qF 'omit `locale`' .claude/agents/writer.md || { echo "FAIL: writer must omit locale when topic.lang is not the site source language"; exit 1; }
grep -qF 'site.sourceLocale' .claude/agents/topic-scout.md || { echo "FAIL: topic-scout must place topics only in the source locale"; exit 1; }
grep -qF 'Avoiding scaled content abuse' seo-rules.md || { echo "FAIL: seo-rules.md must have the scaled-content-abuse section"; exit 1; }
for w in translateLocales sibling-topics; do grep -qF "$w" seo-rules.md || { echo "FAIL: seo-rules.md must mention $w"; exit 1; }; done
for c in no_information_gain invented_experience; do
  grep -qF "$c" .claude/agents/auditor.md || { echo "FAIL: auditor must check $c"; exit 1; }
  grep -qF "$c" seo-rules.md || { echo "FAIL: seo-rules.md must document $c"; exit 1; }
done
grep -qF 'Avoiding scaled content abuse' .claude/agents/writer.md || { echo "FAIL: writer must reference the scaled-content-abuse section"; exit 1; }
# contract 1.21.0: DataForSEO through the hub, one call per market (scout) / per job (researcher), fall back on failure
grep -qF 'scripts/hub.sh keyword-metrics' .claude/agents/topic-scout.md || { echo "FAIL: scout must fetch keyword metrics through hub.sh"; exit 1; }
grep -qF 'once' .claude/agents/topic-scout.md && grep -qF 'Never call it per keyword' .claude/agents/topic-scout.md || { echo "FAIL: scout must make one keyword-metrics call per market"; exit 1; }
grep -qF 'keywordVolumes' .claude/agents/topic-scout.md || { echo "FAIL: scout must skip keywords already in keywordVolumes"; exit 1; }
grep -qF 'dataforseo_cap' .claude/agents/topic-scout.md || { echo "FAIL: scout must fall back on dataforseo_cap"; exit 1; }
grep -qF 'scripts/hub.sh serp' .claude/agents/researcher.md || { echo "FAIL: researcher must fetch the SERP through hub.sh"; exit 1; }
grep -qF 'one call per job' .claude/agents/researcher.md || { echo "FAIL: researcher must make one serp call per job"; exit 1; }
grep -qF 'dataforseo_cap' .claude/agents/researcher.md && grep -qF 'WebSearch the keyword three ways' .claude/agents/researcher.md || { echo "FAIL: researcher must fall back to WebSearch"; exit 1; }
# contract 1.24.0: internal links only to live rows in the article's language
grep -qF 'live: true' .claude/agents/writer.md && grep -qF 'live: true' seo-rules.md || { echo "FAIL: writer must link only live existingArticles"; exit 1; }
grep -qF 'Hub DataForSEO intel (hub contract 1.23.0)' seo-rules.md || { echo "FAIL: seo-rules must document the hub DataForSEO intel"; exit 1; }
grep -qF 'keywordGaps' .claude/agents/topic-scout.md || { echo "FAIL: scout must prefer keywordGaps"; exit 1; }
grep -qF 'difficulty' .claude/agents/topic-scout.md || { echo "FAIL: scout must weigh keyword difficulty"; exit 1; }
grep -qF 'rankings.drops' .claude/skills/weekly-run/SKILL.md || { echo "FAIL: orchestrator must refresh rank drops"; exit 1; }
grep -qF 'peopleAlsoAskQuestions' .claude/agents/researcher.md && grep -qF 'aiOverviewSources' .claude/agents/researcher.md || { echo "FAIL: researcher must use SERP features"; exit 1; }
grep -qF 'Keyword metrics and SERP budget (hub contract 1.21.0)' seo-rules.md || { echo "FAIL: seo-rules must document the keyword metrics / SERP budget"; exit 1; }
for c in 'keyword-metrics)' 'serp)'; do grep -qF "  $c" scripts/hub.sh || { echo "FAIL: hub.sh must expose $c"; exit 1; }; done
echo "agents.test.sh: all passed"
