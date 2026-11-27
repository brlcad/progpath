/* CMake probes need an RTEMS application configuration to link real symbols. */
#include <bsp.h>
#include <stdlib.h>

int main(void);

static void *POSIX_Init(void *arg)
{
    (void)arg;
    exit(main());
}

#define CONFIGURE_APPLICATION_DOES_NOT_NEED_CLOCK_DRIVER
#define CONFIGURE_APPLICATION_NEEDS_CONSOLE_DRIVER
#define CONFIGURE_POSIX_INIT_THREAD_TABLE
#define CONFIGURE_MAXIMUM_POSIX_THREADS 1
#define CONFIGURE_INIT
#include <rtems/confdefs.h>
