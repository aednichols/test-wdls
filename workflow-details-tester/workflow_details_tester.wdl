version 1.1

import "https://raw.githubusercontent.com/aednichols/test-wdls/master/workflow-details-tester/tasks.wdl" as tasks
import "https://raw.githubusercontent.com/aednichols/test-wdls/master/workflow-details-tester/outer_subworkflow.wdl" as outer

# A test workflow for the Terra workflow details page (call table, scatters, subworkflows, attempts, call caching).
# Every message is lorem ipsum so it's obviously a test; call names say what each one tests.
# The tasks are tiny; the point is the metadata.
#
#   Top-level call               What it does
#   ---------------------------  ---------------------------------------------------------------------------------
#   PlainTask                    One task, nothing special. Cache hit when rerun.
#   CachingDisabled              Volatile, so call caching shows Disabled. Its random ID makes each run unique.
#   ScatteredTask                Scattered task, one shard per word.
#   ScatterAt<line>_<col>        Scatter nested in a scatter (NestedScatterTask), which Cromwell runs as a hidden
#                                subworkflow named after the inner scatter's position.
#   ScatteredSubworkflow         Scattered subworkflow.
#   Subworkflow                  Subworkflow, containing a scatter and another subworkflow.
#   ConditionalInScatter         Skipped for "ipsum", so shard 1 is missing.
#   FailsOnceThenSucceeds        Two attempts: Retryable, then Succeeded.            (needs scratch_dir)
#   ScatterWithOneRetriedShard   Only shard 1 ("ipsum") fails once and is retried.   (needs scratch_dir)
#   VeryLongCallName...          Very long call name, to check truncation.
#   GatherEverything             Waits for everything above.
#   FailsEveryAttempt            Fails on both attempts, last of all.                (include_permanent_failure)
workflow WorkflowDetailsTester {
  input {
    # One shard per word in every scatter
    Array[String] words = ["lorem", "ipsum", "dolor"]
    # Shards per word in the nested scatter
    Int nested_width = 2
    # Seconds each task sleeps, so you can watch calls run. 0 is fastest.
    Int sleep_seconds = 30
    # A gs:// folder the workflow can write to, e.g. "gs://<workspace bucket>/workflow-details-tester-scratch".
    # Leave it unset to skip the retry calls.
    String? scratch_dir
    # Fail the workflow at the very end, after everything else has finished
    Boolean include_permanent_failure = false
    # Preemptible tries for the ScatteredTask shards; above 0, preemptions may add attempts of their own
    Int preemptible = 0
  }

  call tasks.Say as PlainTask {
    input: text = "Lorem ipsum dolor sit amet", sleep_seconds = sleep_seconds
  }

  call tasks.Nonce as CachingDisabled

  scatter (word in words) {
    call tasks.Say as ScatteredTask {
      input: text = "Dolor (" + word + ")", sleep_seconds = sleep_seconds, preemptible = preemptible
    }
  }

  # Cromwell runs the inner scatter as a hidden subworkflow named after its position in this file: ScatterAt56_14
  scatter (word in words) {
    scatter (i in range(nested_width)) {
      call tasks.Say as NestedScatterTask {
        input: text = "Sit amet " + i + " (" + word + ")", sleep_seconds = sleep_seconds
      }
    }
  }

  scatter (word in words) {
    call outer.OuterSubworkflow as ScatteredSubworkflow {
      input: word = word, sleep_seconds = sleep_seconds
    }
  }

  call outer.OuterSubworkflow as Subworkflow {
    input: word = "consectetur", sleep_seconds = sleep_seconds
  }

  scatter (word in words) {
    if (word != "ipsum") {
      call tasks.Say as ConditionalInScatter {
        input: text = "Magna (" + word + ")", sleep_seconds = sleep_seconds
      }
    }
  }

  if (defined(scratch_dir)) {
    String marker_dir = select_first([scratch_dir]) + "/" + CachingDisabled.nonce

    call tasks.FailOnce as FailsOnceThenSucceeds {
      input: text = "amet", marker_dir = marker_dir, sleep_seconds = sleep_seconds
    }

    scatter (word in words) {
      call tasks.FailOnce as ScatterWithOneRetriedShard {
        input: text = "elit-" + word, marker_dir = marker_dir, fail_first_attempt = word == "ipsum", sleep_seconds = sleep_seconds
      }
    }
  }

  call tasks.Say as VeryLongCallNameToCheckTruncationLoremIpsumDolorSitAmetConsecteturAdipiscingElitSedDoEiusmodTempor {
    input: text = "Sed do eiusmod tempor incididunt ut labore et dolore magna aliqua", sleep_seconds = sleep_seconds
  }

  # Waits for everything above by taking a piece of each
  call tasks.Say as GatherEverything {
    input:
      text = "Aliqua: " + PlainTask.out + " / " + ScatteredTask.out[0] + " / " + NestedScatterTask.out[0][0]
        + " / " + ScatteredSubworkflow.plain_out[0] + " / " + Subworkflow.inner_plain_out
        + " / " + length(select_all(ConditionalInScatter.out)) + " magna / " + select_first([FailsOnceThenSucceeds.out, "no amet"])
        + " / " + VeryLongCallNameToCheckTruncationLoremIpsumDolorSitAmetConsecteturAdipiscingElitSedDoEiusmodTempor.out,
      sleep_seconds = sleep_seconds
  }

  if (include_permanent_failure) {
    call tasks.AlwaysFail as FailsEveryAttempt {
      input: text = "Fugiat after " + GatherEverything.out
    }
  }

  output {
    String gathered = GatherEverything.out
    String nonce = CachingDisabled.nonce
  }
}
