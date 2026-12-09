component displayName="AvailabilityRule" persistent="true" table="AvailabilityRule" output="no" hint="One weekly time range when the blog owner takes bookings, eg. Tuesday 09:00-12:00 (2026-10-14). Times are wall-clock times in the blog's time zone (Blog Settings), so daylight saving changes never move them. LocationOptionRef 0 = the general hours; a location with its own rules uses those instead. BookingTypeRef is kept for per-type hours later (0 = every type). Managed by models/Bookings.cfc." {

	property name="AvailabilityRuleId" fieldtype="id" generator="native" setter="false";
	property name="BlogRef" ormtype="int" default="0";
	property name="BookingTypeRef" ormtype="int" default="0";
	property name="LocationOptionRef" ormtype="int" default="0";
	// 1 = Sunday ... 7 = Saturday, as ColdFusion's dayOfWeek().
	property name="DayOfWeek" ormtype="int" default="2";
	// "HH:mm", 24-hour.
	property name="StartTime" ormtype="string" length="5" default="09:00";
	property name="EndTime" ormtype="string" length="5" default="17:00";
	property name="Date" ormtype="timestamp";
}
