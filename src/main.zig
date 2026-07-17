export fn _start() linksection(".text._start") callconv(.naked) noreturn {
    asm volatile (
    // lower to el2 if on el3
        \\mrs x0, CurrentEL
        \\lsr x0, x0, #2
        \\cmp x0, #3
        \\b.ne 1f
        \\mov x0, #0x531
        \\msr scr_el3, x0
        \\mov x0, #0x3C9
        \\msr spsr_el3, x0
        \\adr x0, 1f
        \\msr elr_el3, x0
        \\eret

        // set counter read access on el2
        \\1: 
        \\mov x0, #1
        \\msr cnthctl_el2, x0
        // lower to el1, uncondionally
        \\mov x0, #(1 << 31) 
        \\msr hcr_el2, x0
        \\ldr x0, =0x30d00800
        \\msr sctlr_el1, x0
        \\mov x0, #0x3C5
        \\msr spsr_el2, x0
        \\adr x0, 2f
        \\msr elr_el2, x0
        \\eret

        // check for main core and skip it to 4 (main jump)
        // park other cores
        \\2: mrs x0, mpidr_el1
        \\and x0, x0, #3
        \\cbz x0, 4f

        // spin sleep
        \\3: wfe
        \\b 3b

        // set stack pointer
        \\4: ldr x0, =_start
        \\mov sp, x0
        \\b main
        ::: .{ .x0 = true, .memory = true });
}

inline fn zeroBss() void {
    const start = @extern([*]u8, .{ .name = "__bss_start" });
    const end = @extern([*]u8, .{ .name = "__bss_end" });
    const len = end - start;
    @memset(start[0..len], 0);
}

export fn main() callconv(.c) noreturn {
    zeroBss();
    ledBlink();
}

fn ledBlink() noreturn {
    const led_pin = 42;
    const blink_delay_ms = 100;

    const delay_ticks = @divTrunc(timer.readFreq(), 1000) * blink_delay_ms;
    gpio.funcSelect(led_pin, .output);

    var current = false;
    var last_clock = timer.readCounter();
    gpio.clear(led_pin);

    while (true) {
        const counter = timer.readCounter();
        if (counter -% last_clock >= delay_ticks) {
            if (!current) {
                gpio.set(led_pin);
                current = true;
            } else {
                gpio.clear(led_pin);
                current = false;
            }
            last_clock = counter;
        }
    }
}

const timer = struct {
    pub fn readFreq() u64 {
        return asm volatile ("mrs %[ret], CNTFRQ_EL0"
            : [ret] "=r" (-> u64),
        );
    }

    pub fn readCounter() u64 {
        return asm volatile ("mrs %[ret], CNTPCT_EL0"
            : [ret] "=r" (-> u64),
        );
    }
};

const gpio = struct {
    const base_mem: [*]align(4) u8 = @ptrFromInt(0xFE200000);

    const func_registers: [*]volatile u32 = @ptrCast(base_mem + 0);
    pub const FuncSelect = enum(u3) {
        input = 0,
        output = 1,

        // other 2 - 7 are alt function 0-5
        _,
    };

    fn checkPin(pin: comptime_int) void {
        if (pin < 0 or pin > 57) @compileError("gpio pin out of bounds");
    }

    pub fn funcSelect(pin: comptime_int, func: FuncSelect) void {
        checkPin(pin);
        const register_index = pin / 10;
        const shift = (pin % 10) * 3;
        const mask = ~(@as(u32, 0b111) << shift);
        const current = func_registers[register_index] & mask;
        const val = @as(u32, @intFromEnum(func)) << shift;
        func_registers[register_index] = current | val;
    }

    const set_registers: [*]volatile u32 = @ptrCast(base_mem + 0x1C);
    pub fn set(pin: comptime_int) void {
        checkPin(pin);
        const register_index = if (pin < 32) 0 else 1;
        const bit = if (pin < 32) pin else pin - 32;
        set_registers[register_index] = 1 << bit;
    }

    const clear_registers: [*]volatile u32 = @ptrCast(base_mem + 0x28);
    pub fn clear(pin: comptime_int) void {
        checkPin(pin);
        const register_index = if (pin < 32) 0 else 1;
        const bit = if (pin < 32) pin else pin - 32;
        clear_registers[register_index] = 1 << bit;
    }
};
