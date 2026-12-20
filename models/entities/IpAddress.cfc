component displayName="IpAddress" persistent="true" table="IpAddress" output="no" hint="ORM logic for the new IPAddress table" {

	property name="IpAddressId" fieldtype="id" generator="native" setter="false";
	// There are many IP addresses for a blog
	property name="BlogRef" ormtype="int" fieldtype="many-to-one" cfc="Blog" fkcolumn="BlogRef" cascade="all";
	// 45 (2026-12-16): the longest written IPv6 address (with an IPv4 tail) is 45 characters. It was 25, so long IPv6 addresses
	// couldn't be logged. The update script widens the column on existing blogs (DatabaseUpdater.cfc widenColumn).
	property name="IpAddressString" ormtype="string" column="IpAddress" length="45" default="";
	// Added for the Ban Visitors admin interface (createAdminInterfaceWindow(66)). When true, any anonymous visitor using this IP is blocked. See application.blog.visitors.isVisitorBanned().
	property name="Ban" ormtype="boolean" default="false";
	property name="Note" ormtype="string" default="" length="255" hint="Optional reason/notes entered by the admin when banning this IP.";
	property name="BanDate" ormtype="timestamp" nullable="true" hint="When this IP was banned. Set by application.blog.visitors.setIpAddressBan() and shown on the Banned Users grid (createAdminInterfaceWindow(67)). Cleared when the IP is unbanned.";
	property name="Date" ormtype="timestamp";
	// Where the address is (2026-12-16, the Visitor locations plugin): looked up once, when the address is first logged
	// (Visitors.cfc saveIpAddress), from a database on the blog's own server. Empty when no plugin provides locations.
	// GeoSource names the data, eg. dbip-city-lite-2026-12; it is set even when the address wasn't found, so it isn't looked up again.
	property name="CountryCode" ormtype="string" length="2" nullable="true";
	property name="Country" ormtype="string" length="80" nullable="true";
	property name="Region" ormtype="string" length="100" nullable="true";
	property name="City" ormtype="string" length="100" nullable="true";
	// Only with the plugin's "Save coordinates too" switch: the approximate centre of the city or region, as text (eg. 51.5142).
	property name="Latitude" ormtype="string" length="20" nullable="true";
	property name="Longitude" ormtype="string" length="20" nullable="true";
	property name="GeoSource" ormtype="string" length="40" nullable="true";
}
