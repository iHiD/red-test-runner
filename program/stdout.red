Red [
    title: "Stdout"
    purpose: "Sends what the program prints, with the line that printed it"
]

; Red's console functions are compiled, and `probe` calls the native `print` directly, so each print function is replaced on its own.
; The replacements aren't [no-trace], so the tracer still sees the code that `print [walk 2]` runs.
; Their own code isn't in main.red, so the tracer sends nothing for it.
worlds-stdout: context [
    line-now: func [[no-trace]] [
        any [all [value? 'worlds-lines worlds-lines/current] ""]
    ]

    send: func [[no-trace] line text [string!]] [
        interop/event "stdout_written" reduce [line text]
    ]

    print: func [value [any-type!] /local line] [
        line: line-now
        send line append either block? :value [form reduce value] [form :value] newline
    ]

    prin: func [value [any-type!] /local line] [
        line: line-now
        send line either block? :value [form reduce value] [form :value]
    ]

    probe: func [value [any-type!] /local line] [
        line: line-now
        send line append mold :value newline
        :value
    ]
]

set 'print :worlds-stdout/print
set 'prin :worlds-stdout/prin
set 'probe :worlds-stdout/probe
