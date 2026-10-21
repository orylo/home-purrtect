# Snake redraw and reentry implementation plan

**Goal:** Replace oversized coiled snake art with fine-ink long-body animation and readable offscreen attacks.
**Architecture:** Keep Enemy damage/save contracts and car boss unchanged. Install versioned generated sheets; snake controller owns alternating-side warnings, contact frames and recovery.
**Tech Stack:** Godot 4.6.3, built-in ImageGen, Pillow asset extraction.
**Spec:** User approved long-body redraw, varied patterns, offscreen exit/reentry. Existing palette/identity retained.

- [x] Generate and inspect six-frame slither, bite, tail and overhead slam drawings. Preserve alpha; no interpolated/duplicate drawings counted.
- [x] Install versioned frames with a common foot anchor and measured contact coordinates. Keep originals and repeatable installer.
- [x] Implement snake-only offscreen travel, side warning, low pass, tail sweep and locked-target overhead strike. No damage while hidden; four seconds recovery.
- [x] Pin contact frame, warning safety, alternating direction, jump clearance, pause/stun and small viewport behavior in real engine QA.
- [x] Inspect captured gameplay, run regression and earned-resource boss/campaign check, export release.
- [x] Update STATUS, balance/event notes, provenance/report and commit locally. Do not push.

Review focus: invisible damage, sprite/hitbox mismatch, tail/body clipping, redraw width vs short screens, interrupted warning/stun.
Execution: Existing user authorization is autonomous implementation; no additional approval gate requested.
