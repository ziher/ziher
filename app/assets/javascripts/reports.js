// Dates of the report period (reports/_period_select) - the same datepicker as in the entry form,
// limited to the selected year
$(function () {
    $(".report-period-date").each(function () {
        var field = $(this);

        field.datepicker({
            minDate: $.datepicker.parseDate("yy-mm-dd", field.data("min")),
            maxDate: $.datepicker.parseDate("yy-mm-dd", field.data("max")),
            numberOfMonths: 3,
            // The month of the date goes first, not in the middle (the default set in application.js):
            // with a date in January the middle position starts the calendar in December of the
            // previous year. The datepicker itself keeps the months before maxDate, but not after minDate.
            showCurrentAtPos: 0
        });
    });
});
