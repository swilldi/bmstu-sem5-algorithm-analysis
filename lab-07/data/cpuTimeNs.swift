func cpuTimeNs() -> UInt64 {
   clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
}
