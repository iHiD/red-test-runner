Red [
    title: "Lines"
    purpose: "Sends each line of main.red as it runs, with the values it sets"
]

; Red's interpreter calls `tracer` before it evaluates each value, after each assignment, and as each function starts and ends.
; The interop layer knows the line of every value in main.red, so the tracer can name the line each value comes from.
worlds-lines: context [
    limit: 10000
    started: 0

    ; Each block of main.red, and for each one a block with a line for each of its values.
    ; A positive line starts a new line in that block, and a negative one carries on a line already started.
    blocks: make hash! []
    infos: copy []

    ; The last block looked up, since most values come from the block before them.
    last-block: none
    last-info: none

    ; The line of the value being evaluated now, which a print or an error reports.
    current: none

    ; The set-words waiting for their values, as [word line] pairs.
    assigning: copy []

    ; The functions running now, as [name line-of-the-call parameters own?] for each, outermost first.
    ; A function is the program's own if its body comes from main.red.
    frames: copy []

    ; The last error raised, its line, and each frame, innermost first, as [line function] pairs.
    last-error: none
    error-line: none
    error-frames: none

    add-block: func [[no-trace] block [any-block!] info [block!]] [
        append/only blocks block
        append/only infos info
    ]

    info-of: func [[no-trace] block [any-block!] /local found] [
        if found: find/same/only blocks block [pick infos index? found]
    ]

    ; Builds `blocks` from the interop layer's table of every value's line.
    build: func [[no-trace] /local info previous index] [
        foreach [position line] interop/slots [
            unless info: info-of head position [
                add-block head position info: copy []
            ]
            index: index? position
            while [index > length? info] [append info 0]
            previous: either index > 1 [absolute info/(index - 1)] [0]
            ; A block or paren starts no line itself, and nor does anything inside a path, such as quit/return.
            poke info index either all [
                line <> previous
                any [block? position paren? position]
                not any [block? position/1 paren? position/1]
            ] [line] [negate line]
        ]
    ]

    ; A function's body is a copy of the block in main.red, so each copy is mapped to the lines of its original.
    register: func [[no-trace] original [any-block!] copied [any-block!] /local info] [
        if all [info: info-of head original not info-of head copied] [
            add-block head copied info
            forall original [
                if all [any-block? original/1 any-block? pick copied index? original] [
                    register original/1 pick copied index? original
                ]
            ]
        ]
    ]

    ; A body copied somewhere else, as in an object made from another, is matched with the one original equal to it.
    find-original: func [[no-trace] block [any-block!] /local matches] [
        matches: collect [
            foreach [position line] interop/slots [
                if all [head? position position == block] [keep/only position]
            ]
        ]
        if 1 = length? matches [register matches/1 block]
        info-of block
    ]

    func*: :func
    function*: :function
    does*: :does
    has*: :has
    set 'func func* [[no-trace] spec [block!] body [block!] /local made] [
        made: func* spec body
        register body body-of :made
        :made
    ]
    set 'function func* [[no-trace] spec [block!] body [block!] /extern /local made] [
        made: either extern [function*/extern spec body] [function* spec body]
        register body body-of :made
        :made
    ]
    set 'does func* [[no-trace] body [block!] /local made] [
        made: does* body
        register body body-of :made
        :made
    ]
    set 'has func* [[no-trace] vars [block!] body [block!] /local made] [
        made: has* vars body
        register body body-of :made
        :made
    ]

    show: func [[no-trace] value [any-type!]] [mold/flat/part :value 200]

    ; A line runs again only once something has happened since it started, such as a call or another line.
    ; So `loop 3 [move]` sends its line before each move, and sends it once when nothing happens on it.
    last-started: none
    exec*: :interop/exec
    interop/exec: func [[no-trace] name [string!] line [integer!] args [block!]] [
        last-started: none
        exec* name line args
    ]

    start-line: func [[no-trace] line [integer!] /local frame] [
        last-started: line
        started: started + 1
        either started > limit [
            if started = (limit + 1) [
                interop/event "lines_stopped" reduce [line]
                recycle/on
            ]
        ] [
            interop/event "line_started" reduce [line]

            ; A function's parameters are sent with its first line.
            if all [frame: last frames frame/3] [
                foreach [name value] frame/3 [
                    interop/event "variable_changed" reduce [line name value]
                ]
                frame/3: none
            ]
        ]
    ]

    ; The words of a function's spec that it takes as arguments, until its first refinement.
    parameters: func [[no-trace] fun [any-function!] /local found] [
        collect [
            foreach item spec-of :fun [
                if refinement? item [break]
                if any [word? item lit-word? item get-word? item] [
                    keep to string! to word! item
                    keep show get/any bind to word! item :fun
                ]
            ]
        ]
    ]

    tracer: func [
        event [word!] code [any-block! none!] offset [integer!] value [any-type!] ref [any-type!] frame [pair!]
        /local info line found
    ] [
        [fetch set prolog epilog error]
        switch event [
            fetch [
                unless same? head code last-block [
                    last-block: head code
                    last-info: any [info-of last-block find-original last-block]
                ]
                if all [last-info line: pick last-info offset + index? code] [
                    current: absolute line
                    if all [line > 0 started <= limit line <> last-started] [start-line line]
                ]
                if any [set-word? :value set-path? :value] [
                    repend assigning [:value either all [last-info line] [current] [none]]
                ]
            ]
            set [
                ; Red 0.6.6's find/last/skip finds nothing, and no line equals a word, so find/last alone is enough.
                if found: find/last/only assigning :ref [
                    line: found/2
                    clear found
                    if all [line started <= limit not any-function? :value] [
                        interop/event "variable_changed" reduce [line to string! to word! :ref show :value]
                    ]
                ]
            ]
            prolog [
                found: to logic! all [block? code any [info-of head code find-original head code]]
                append/only frames reduce [
                    to string! any [all [any-word? :ref to word! :ref] ""]
                    current
                    all [found function? :value parameters :value]
                    found
                ]
            ]
            epilog [
                if found: take/last frames [current: found/2]
            ]
            error [
                last-error: :value
                error-line: current
                error-frames: collect [
                    line: current
                    foreach frame reverse copy frames [
                        if frame/4 [
                            keep line
                            keep frame/1
                            line: frame/2
                        ]
                    ]
                    keep line
                    keep ""
                ]
            ]
        ]
    ]

    ; The console is built in debug mode, which prints a line to stdout each time memory is recycled.
    ; Tracing makes much more garbage, so the recycler waits until the line limit is reached.
    trace: func [[no-trace] code [block!]] [
        build
        recycle/off
        do/trace code :tracer
    ]
]

interop/evaluate: func [[no-trace] code [block!]] [worlds-lines/trace code]
