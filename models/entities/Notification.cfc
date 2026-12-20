component displayName="Notification" persistent="true" table="Notification" output="no" hint="ORM logic for the new Notification table." {

	property name="NotificationId" fieldtype="id" generator="native" setter="false";
	// Many Pods for one blog.
	property name="BlogRef" ormtype="int" fieldtype="many-to-one" cfc="Blog" fkcolumn="BlogRef" cascade="all";
	// Many notifications for a user
	property name="UserRef" ormtype="int" fieldtype="many-to-one" cfc="Users" fkcolumn="UserRef" cascade="all" missingRowIgnored="true";
	// There are many notifications to one kendo theme
	property name="ThemeRef" ormtype="int" fieldtype="many-to-one" cfc="Theme" fkcolumn="ThemeRef" missingRowIgnored="true";
	// Many notifications for one post
	property name="PostRef" ormtype="int" fieldtype="many-to-one" cfc="Post" fkcolumn="PostRef" cascade="all";
	property name="NotificationTitle" ormtype="string" default="" length="240" hint="The title shown on the notification";
	property name="NotificationString" ormtype="string" column="Notification" default="" length="500" hint="The notification body";
	property name="NotificationAction" ormtype="string" default="" length="240" hint="";
	property name="NotificationLink" ormtype="string" default="" length="240" hint="Optional link that occurs when the user clicks on a link";
	property name="Date" ormtype="timestamp";
}
