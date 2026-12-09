component displayName="AvailabilityException" persistent="true" table="AvailabilityException" output="no" hint="A day off, or a day with different hours, eg. a holiday or an afternoon out (2026-10-14). LocationOptionRef 0 = every location. When Closed is false, the StartTime-EndTime range replaces that day's weekly hours. Managed by models/Bookings.cfc." {

	property name="AvailabilityExceptionId" fieldtype="id" generator="native" setter="false";
	property name="BlogRef" ormtype="int" default="0";
	property name="BookingTypeRef" ormtype="int" default="0";
	property name="LocationOptionRef" ormtype="int" default="0";
	// The day, as "yyyy-mm-dd" in the blog's time zone (a string, so no server or database time zone can shift it).
	property name="ExceptionDate" ormtype="string" length="10" default="";
	property name="Closed" ormtype="boolean" default="true";
	// closed (all day), hours (different hours that day) or busy (2026-10-15: the times below can't be booked, the rest of the
	// day's hours can). Empty on rows from before it existed: they follow Closed.
	property name="Kind" ormtype="string" length="10" default="";
	property name="StartTime" ormtype="string" length="5" default="";
	property name="EndTime" ormtype="string" length="5" default="";
	property name="Note" ormtype="string" length="255" default="";
	property name="Date" ormtype="timestamp";
}
