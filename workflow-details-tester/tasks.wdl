version 1.1

# Test tasks, shared by every workflow in this folder. Each one is tiny and cheap;
# what matters is the shape of the metadata Cromwell writes about them.

# Prints its text after an optional pause, so you can watch the call while it's Running.
# Deterministic: rerunning with the same inputs is a call cache hit.
task Say {
  input {
    String text
    Int sleep_seconds = 0
    Int preemptible = 0
  }
  command <<<
    set -euo pipefail
    sleep ~{sleep_seconds}
    echo "~{text}"
  >>>
  output {
    String out = read_string(stdout())
  }
  runtime {
    container: "almalinux:latest"
    predefinedMachineType: "e2-medium"
    disks: "local-disk 10 SSD"
    preemptible: preemptible
  }
}

# A new random ID every run. Volatile, so Cromwell turns call caching off for it (CallCachingOff):
# the Caching column shows Disabled. Other tasks take this ID to make each run's inputs unique.
task Nonce {
  command <<<
    cat /proc/sys/kernel/random/uuid
  >>>
  output {
    String nonce = read_string(stdout())
  }
  runtime {
    container: "almalinux:latest"
    predefinedMachineType: "e2-medium"
    disks: "local-disk 10 SSD"
  }
  meta {
    volatile: true
  }
}

# With fail_first_attempt, attempt 1 fails on purpose and attempt 2 succeeds, so the call has two attempts:
# RetryableFailure, then Done. Attempts share nothing on disk, so attempt 1 leaves a marker file in the bucket
# for attempt 2 to find. marker_dir includes the run's nonce, so every run starts fresh (and is a cache miss).
task FailOnce {
  input {
    String text
    String marker_dir
    Boolean fail_first_attempt = true
    Int sleep_seconds = 0
  }
  String marker = marker_dir + "/" + text + ".attempted"
  command <<<
    set -euo pipefail
    sleep ~{sleep_seconds}
    if [ "~{fail_first_attempt}" != "true" ]; then
      echo "~{text}: no retry needed"
    elif gcloud storage ls "~{marker}" > /dev/null 2>&1; then
      echo "~{text}: attempt 2 succeeds"
    else
      echo "Lorem ipsum dolor sit amet" > attempted.txt
      gcloud storage cp attempted.txt "~{marker}"
      echo "~{text}: attempt 1 fails on purpose; Cromwell retries it (maxRetries: 1)" >&2
      exit 1
    fi
  >>>
  output {
    String out = read_string(stdout())
  }
  runtime {
    container: "gcr.io/google.com/cloudsdktool/google-cloud-cli:slim"
    predefinedMachineType: "e2-medium"
    disks: "local-disk 10 SSD"
    maxRetries: 1
  }
}

# Always fails, on both attempts, with a message in stderr: a Failed call with failure messages.
task AlwaysFail {
  input {
    String text
  }
  command <<<
    echo "~{text}: fails on purpose, every attempt" >&2
    exit 1
  >>>
  output {
    String out = read_string(stdout())
  }
  runtime {
    container: "almalinux:latest"
    predefinedMachineType: "e2-medium"
    disks: "local-disk 10 SSD"
    maxRetries: 1
  }
}
