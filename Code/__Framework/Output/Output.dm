/* Guide
    You should have an instance of this per control, ie a specific output in the skin
    These instances should be attached to the player's mob,
        and should be setup with their client
        it's important that we reference the client so that these don't break if
        the player switches between mobs
        this also means a player can still receive outputs even if
        they disconnect from the mob
    
    mob
        New(...)
            ..(...)
            createOutput("sayOutput", "skinWindow.skinControl", client, "<span style='color: #XXX;'>", "</span>")
            
        
        proc/something()
            ...
            outputs["sayOutput"].outputText("This is a message")
    
    Additionally, if these outputs are defined for mobs, we can also call it within iterations

    for(var/mob/m in something)
        m.outputs["sayOutput"].output(text)
*/
mob
    var/tmp/list/Output/outputs = alist()

    proc
        createOutput(name, controlName, formatStart, formatEnd)
            if(!istext(name) || !length(name) || !istext(controlName) || !length(controlName) || !istype(client, /client))
                return FALSE
            var/Output/output = Output(controlName, client, formatStart, formatEnd)
            outputs[name] = output
        
        cleanupOutputs()
            // AUDIT-01 fix: del output on datum violates no-del standard. Just clear the list.
            outputs = alist()
        
        getOutput(name)
            if(!istext(name) || !length(name) || !outputs[name])
                // CON-03 fix: removed debug src<<"FAILED" that leaked to player screen
                return FALSE
            return outputs[name]

Output
    var
        controlName
        client/observer
        formatStart
        formatEnd
    
    var/valid = FALSE

    New(_controlName, client/_observer, _formatStart, _formatEnd)
        ..()
        // AUDIT-02 fix: del src in New() violates no-del standard; use validity flag instead.
        // Output() factory proc returns null when !valid.
        if(!istext(_controlName) || !length(_controlName) || !istype(_observer, /client))
            return
        controlName = _controlName
        observer = _observer
        formatStart = _formatStart
        formatEnd = _formatEnd
        valid = TRUE

    
    proc
        setControlName(_controlName)
            if(!istext(_controlName) || !length(_controlName))
                return FALSE
            controlName = _controlName
            return TRUE
        
        setObserver(client/_observer)
            if(!istype(_observer, /client))
                return FALSE
            observer = _observer
            return TRUE
        
        setFormatStart(_formatStart)
            if(!istext(_formatStart) || !length(_formatStart))
                return FALSE
            formatStart = _formatStart
            return TRUE
        
        setFormatEnd(_formatEnd)
            if(!istext(_formatEnd) || !length(_formatEnd))
                return FALSE
            formatEnd = _formatEnd
            return TRUE
        
        outputToControl(text, _controlName, _formatStart, _formatEnd, color, useRaw = FALSE)
            if(!istext(text) || !length(text) || !istext(_controlName) || !length(_controlName))
                return FALSE
            if(!_formatStart)
                _formatStart = formatStart
            if(!_formatEnd)
                _formatEnd = formatEnd
            if(istext(color) && length(color))
                _formatStart = "<span style='color:[color];'>"
                _formatEnd = "</span>"
            var/message
            if(useRaw)
                message = text
            else
                message = "[_formatStart][text][_formatEnd]"
            observer << output(message, _controlName)
            return TRUE

        outputText(text)
            return outputToControl(text, controlName)
        
        outputRaw(text)
            return outputToControl(text, controlName, useRaw=TRUE)
        
        outputTextFormatted(text, _formatStart, _formatEnd)
            return outputToControl(text, controlName, _formatStart, _formatEnd)
        
        outputTextWithColor(text, _color)
            // CON-02 fix: was outputToControl(text, color=_color) — missing 2nd positional
            // arg (_controlName), so the null check failed and nothing was ever output.
            return outputToControl(text, controlName, color = _color)


proc/Output(controlName, client/observer, formatStart, formatEnd)
    // AUDIT-02 fix: return null instead of a partially-constructed datum on bad args.
    var/Output/o = new /Output(controlName, observer, formatStart, formatEnd)
    if(!o.valid)
        return null
    return o
