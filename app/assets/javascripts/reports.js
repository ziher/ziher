// The two dates of the report period (shared/_period_select) are buttons, each opening a calendar
// of the selected year. The report is loaded again as soon as a day is picked, like after choosing
// the unit or the year.
$(function () {
    $(".report-period-toggle").on("click", function () {
        $(this).attr("aria-expanded", "true").addClass("hidden").next().removeClass("hidden").find("button").first().trigger("focus");
    });

    $(".report-period-date").each(function () {
        var field = $(this).find("input");   // holds the date; the calendar belongs to it
        var button = $(this).find("button");

        field.datepicker({
            dateFormat: "yy-mm-dd",
            minDate: $.datepicker.parseDate("yy-mm-dd", field.attr("data-min")),
            maxDate: $.datepicker.parseDate("yy-mm-dd", field.attr("data-max")),
            // Three months like in the entry form, with a list to go straight to another month (the
            // list shows the short names of the months, so it gets the full ones). The month of
            // the date goes first, not in the middle: in the middle a date in January would start
            // the calendar in December of the previous year.
            numberOfMonths: 3,
            showCurrentAtPos: 0,
            changeMonth: true,
            monthNamesShort: $.datepicker.regional["pl"].monthNames,
            onSelect: function () {
                reportPeriodChanged(this);
            },
            // closed without picking a day (Esc, a click somewhere else): back to the button
            onClose: function () {
                button.trigger("focus");
            }
        });

        button.on("click", function () {
            field.datepicker("show");
        });
    });
});

// changed - the field with the date that has just been picked
function reportPeriodChanged(changed) {
    var form = changed.form;
    var from = form.elements["from"];
    var to = form.elements["to"];

    // The dates are RRRR-MM-DD, so they compare like dates. When the picked date passes the other
    // one, the other one goes back to its end of the year.
    if (from.value > to.value) {
        if (changed === from) {
            to.value = to.getAttribute("data-max");
        } else {
            from.value = from.getAttribute("data-min");
        }
    }

    form.submit();
}
