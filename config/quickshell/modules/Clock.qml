import QtQuick
import Quickshell
import qs
import "../components"
import "../components/format.js" as Format

BarModule {
  id: root
  sock: "kmdot-calendar"
  textSize: 13
  opticalTextCenter: true

  SystemClock {
    id: clock
    precision: SystemClock.Minutes
  }

  text: root.formatClock(clock.date)

  function formatClock(date) {
    var days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    var months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    return '<font color="' + Colors.text_alt + '">' + days[date.getDay()] + ", "
      + months[date.getMonth()] + " " + date.getDate() + ' · </font>'
      + '<b>' + Format.formatHourMinute(date.getTime() / 1000) + '</b>'
  }
}
