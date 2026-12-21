// Freestanding RV32I. Only volatile 32-bit accesses trigger commands.
typedef unsigned int word;
#define IO(a) (*(volatile word *)(a))
enum { RUN=256, FIRST=260, LIMIT=264, IDLE=268, FETCH=272,
       LAUNCH=276, DONE=280, SAVE=284, FINISH=288 };
static inline void wait_idle(void) { while (!IO(IDLE)) {} }

__attribute__((noreturn,section(".entry"))) void _start(void) {
    for (;;) {
        while (!IO(RUN)) {}
        word current=IO(FIRST), end=IO(LIMIT);
        IO(FETCH)=current;
        do {
            wait_idle();
            IO(LAUNCH)=current;
            if (current+1 != end) IO(FETCH)=current+1;
            while (!IO(DONE)) {}
            wait_idle();
            IO(SAVE)=current;
            wait_idle();
        } while (++current != end);
        IO(FINISH)=current;
    }
}
