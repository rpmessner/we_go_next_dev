| From | Event | Guard | To | Effects |
|---|---|---|---|---|
| waiting | encounter_start | always | in_progress | progress |
| in_progress | encounter_end | always | importing |  |
| importing | imported_short_reset | always | skipped | hide |
| importing | imported | always | projecting |  |
| projecting | projected | always | building_gold |  |
| building_gold | built | always | checking | built |
| checking | checks_done | current | ready | show |
| checking | check_failed | current | ready_partial | partial |
| checking | checks_done | old_rules | stale | stale |
| checking | check_failed | old_rules | stale | stale |
| importing | step_failed | always | failed | error, attempt |
| projecting | step_failed | always | failed | error, attempt |
| building_gold | step_failed | always | failed | error, attempt |
| failed | retry | can_retry | importing |  |
| ready | rules_changed | always | stale | invalidate, stale |
| ready_partial | rules_changed | always | stale | invalidate, stale |
| stale | rebuild | always | projecting |  |
| waiting | encounter_end | always | waiting |  |
| waiting | imported_short_reset | always | waiting |  |
| waiting | imported | always | waiting |  |
| waiting | projected | always | waiting |  |
| waiting | built | always | waiting |  |
| waiting | checks_done | always | waiting |  |
| waiting | check_failed | always | waiting |  |
| waiting | step_failed | always | waiting |  |
| waiting | retry | always | waiting |  |
| waiting | rules_changed | always | waiting | invalidate |
| waiting | rebuild | always | waiting |  |
| waiting | done | always | waiting |  |
| in_progress | encounter_start | always | in_progress |  |
| in_progress | imported_short_reset | always | in_progress |  |
| in_progress | imported | always | in_progress |  |
| in_progress | projected | always | in_progress |  |
| in_progress | built | always | in_progress |  |
| in_progress | checks_done | always | in_progress |  |
| in_progress | check_failed | always | in_progress |  |
| in_progress | step_failed | always | in_progress |  |
| in_progress | retry | always | in_progress |  |
| in_progress | rules_changed | always | in_progress | invalidate |
| in_progress | rebuild | always | in_progress |  |
| in_progress | done | always | in_progress |  |
| importing | encounter_start | always | importing |  |
| importing | encounter_end | always | importing |  |
| importing | projected | always | importing |  |
| importing | built | always | importing |  |
| importing | checks_done | always | importing |  |
| importing | check_failed | always | importing |  |
| importing | retry | always | importing |  |
| importing | rules_changed | always | importing | invalidate |
| importing | rebuild | always | importing |  |
| importing | done | always | importing |  |
| projecting | encounter_start | always | projecting |  |
| projecting | encounter_end | always | projecting |  |
| projecting | imported_short_reset | always | projecting |  |
| projecting | imported | always | projecting |  |
| projecting | built | always | projecting |  |
| projecting | checks_done | always | projecting |  |
| projecting | check_failed | always | projecting |  |
| projecting | retry | always | projecting |  |
| projecting | rules_changed | always | projecting | invalidate |
| projecting | rebuild | always | projecting |  |
| projecting | done | always | projecting |  |
| building_gold | encounter_start | always | building_gold |  |
| building_gold | encounter_end | always | building_gold |  |
| building_gold | imported_short_reset | always | building_gold |  |
| building_gold | imported | always | building_gold |  |
| building_gold | projected | always | building_gold |  |
| building_gold | checks_done | always | building_gold |  |
| building_gold | check_failed | always | building_gold |  |
| building_gold | retry | always | building_gold |  |
| building_gold | rules_changed | always | building_gold | invalidate |
| building_gold | rebuild | always | building_gold |  |
| building_gold | done | always | building_gold |  |
| checking | encounter_start | always | checking |  |
| checking | encounter_end | always | checking |  |
| checking | imported_short_reset | always | checking |  |
| checking | imported | always | checking |  |
| checking | projected | always | checking |  |
| checking | built | always | checking |  |
| checking | checks_done | always | checking |  |
| checking | check_failed | always | checking |  |
| checking | step_failed | always | checking |  |
| checking | retry | always | checking |  |
| checking | rules_changed | always | checking | invalidate |
| checking | rebuild | always | checking |  |
| checking | done | always | checking |  |
| ready | encounter_start | always | ready |  |
| ready | encounter_end | always | ready |  |
| ready | imported_short_reset | always | ready |  |
| ready | imported | always | ready |  |
| ready | projected | always | ready |  |
| ready | built | always | ready |  |
| ready | checks_done | always | ready |  |
| ready | check_failed | always | ready |  |
| ready | step_failed | always | ready |  |
| ready | retry | always | ready |  |
| ready | rebuild | always | ready |  |
| ready | done | always | ready |  |
| ready_partial | encounter_start | always | ready_partial |  |
| ready_partial | encounter_end | always | ready_partial |  |
| ready_partial | imported_short_reset | always | ready_partial |  |
| ready_partial | imported | always | ready_partial |  |
| ready_partial | projected | always | ready_partial |  |
| ready_partial | built | always | ready_partial |  |
| ready_partial | checks_done | always | ready_partial |  |
| ready_partial | check_failed | always | ready_partial |  |
| ready_partial | step_failed | always | ready_partial |  |
| ready_partial | retry | always | ready_partial |  |
| ready_partial | rebuild | always | ready_partial |  |
| ready_partial | done | always | ready_partial |  |
| skipped | encounter_start | always | skipped |  |
| skipped | encounter_end | always | skipped |  |
| skipped | imported_short_reset | always | skipped |  |
| skipped | imported | always | skipped |  |
| skipped | projected | always | skipped |  |
| skipped | built | always | skipped |  |
| skipped | checks_done | always | skipped |  |
| skipped | check_failed | always | skipped |  |
| skipped | step_failed | always | skipped |  |
| skipped | retry | always | skipped |  |
| skipped | rules_changed | always | skipped | invalidate |
| skipped | rebuild | always | skipped |  |
| skipped | done | always | skipped |  |
| failed | encounter_start | always | failed |  |
| failed | encounter_end | always | failed |  |
| failed | imported_short_reset | always | failed |  |
| failed | imported | always | failed |  |
| failed | projected | always | failed |  |
| failed | built | always | failed |  |
| failed | checks_done | always | failed |  |
| failed | check_failed | always | failed |  |
| failed | step_failed | always | failed |  |
| failed | retry | always | failed |  |
| failed | rules_changed | always | failed | invalidate |
| failed | rebuild | always | failed |  |
| failed | done | always | failed |  |
| stale | encounter_start | always | stale |  |
| stale | encounter_end | always | stale |  |
| stale | imported_short_reset | always | stale |  |
| stale | imported | always | stale |  |
| stale | projected | always | stale |  |
| stale | built | always | stale |  |
| stale | checks_done | always | stale |  |
| stale | check_failed | always | stale |  |
| stale | step_failed | always | stale |  |
| stale | retry | always | stale |  |
| stale | rules_changed | always | stale | invalidate |
| stale | done | always | stale |  |
