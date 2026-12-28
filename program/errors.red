Red [
    title: "Errors"
    purpose: "Sends the error that stops the program, with its line, its type and where it happened"
]

worlds-errors: context [
    ; "*** Math Error: attempt to divide by zero" gives "attempt to divide by zero".
    ; A syntax error's message starts with its line, as in "(line 3) invalid integer at 12abc", which is dropped too.
    message-of: func [[no-trace] error [error!] /local text] [
        text: first split form error newline
        if find/match text "*** " [text: any [find/tail text ": " text]]
        if all [error/type = 'syntax find/match text "(line "] [text: any [find/tail text ") " text]]
        text
    ]

    ; The lexer puts the line into a syntax error's first argument, as "(line 3)".
    syntax-line: func [[no-trace] error [error!]] [
        all [string? error/arg1 find/match error/arg1 "(line " load copy/part skip error/arg1 6 find error/arg1 ")"]
    ]

    report: func [[no-trace] error [error!] /local line kind traced frames] [
        ; A runner that traces lines knows the exact line, and each function that was running.
        traced: all [value? 'worlds-lines same? error worlds-lines/last-error]

        ; A syntax error from `load` in main.red is a run-time error, and its code is in main.red.
        either all [error/type = 'syntax not traced not interop/line-of error/near] [
            kind: "syntax"
            line: any [syntax-line error all [error/id = 'no-header 1]]
        ] [
            kind: "runtime"
            line: either traced [worlds-lines/error-line] [interop/line-of error/near]
        ]
        interop/event "error_raised" reduce [
            kind any [line ""] rejoin [error/type "/" error/id] message-of error "file" "main.red"
        ]
        if kind = "runtime" [
            frames: either traced [worlds-lines/error-frames] [reduce [line ""]]
            foreach [line name] frames [
                interop/event "error_frame_added" reduce [any [line ""] "main.red" name]
            ]
        ]
        report* error
    ]
    report*: :interop/report
]

interop/report: :worlds-errors/report
