version 1.1

import "tasks.wdl" as tasks

# Innermost subworkflow, called from OuterSubworkflow: a third level for the subworkflow breadcrumbs.
workflow InnerSubworkflow {
  input {
    String word = "adipiscing"
    Int sleep_seconds = 0
  }

  call tasks.Say as PlainTaskInInnerSubworkflow {
    input: text = "Labore (" + word + ")", sleep_seconds = sleep_seconds
  }

  scatter (i in range(2)) {
    call tasks.Say as ScatteredTaskInInnerSubworkflow {
      input: text = "Dolore " + i + " (" + word + ")", sleep_seconds = sleep_seconds
    }
  }

  output {
    String plain_out = PlainTaskInInnerSubworkflow.out
    Array[String] scattered_out = ScatteredTaskInInnerSubworkflow.out
  }
}
