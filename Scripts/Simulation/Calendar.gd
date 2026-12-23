extends Reference
# Day 0 is 1 January 2014.

const START_UNIX = 1388534400
const MONTHS = ["January", "February", "March", "April", "May", "June", "July",
	"August", "September", "October", "November", "December"]

static func date_of(day):
	return OS.get_datetime_from_unix_time(START_UNIX + day * 86400)

static func text(day):
	var d = date_of(day)
	return "%d %s %d" % [d.day, MONTHS[d.month - 1], d.year]
