// The period of a report is chosen with two lists of months (reports/_period_select). The report is
// loaded again as soon as one of them changes, like after choosing the unit or the year.
function reportPeriodChanged(changed) {
    var form = changed.form;
    var from = form.elements["from"];
    var to = form.elements["to"];

    // The values are dates (RRRR-MM-DD), so they compare like dates. When the changed end passes
    // the other one, the other one goes back to its end of the year.
    if (from.value > to.value) {
        if (changed === from) {
            to.selectedIndex = to.options.length - 1;
        } else {
            from.selectedIndex = 0;
        }
    }

    form.submit();
}
