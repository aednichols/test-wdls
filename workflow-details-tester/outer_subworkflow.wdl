version 1.1

import "tasks.wdl" as tasks
import "inner_subworkflow.wdl" as inner

# Subworkflow, called from WorkflowDetailsTester both on its own and scattered. It calls InnerSubworkflow, a subworkflow of its own.
workflow OuterSubworkflow {
  input {
    String word = "consectetur"
    Int sleep_seconds = 0
  }

  call tasks.Say as PlainTaskInSubworkflow {
    input: text = "Tempor (" + word + ")", sleep_seconds = sleep_seconds
  }

  scatter (i in range(2)) {
    call tasks.Say as ScatteredTaskInSubworkflow {
      input: text = "Incididunt " + i + " (" + word + ")", sleep_seconds = sleep_seconds
    }
  }

  call inner.InnerSubworkflow as SubworkflowInSubworkflow {
    input: word = word, sleep_seconds = sleep_seconds
  }

  output {
    String plain_out = PlainTaskInSubworkflow.out
    Array[String] scattered_out = ScatteredTaskInSubworkflow.out
    String inner_plain_out = SubworkflowInSubworkflow.plain_out
  }
}
