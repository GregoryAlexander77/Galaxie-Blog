component displayName="ContentOutputTheme" persistent="true" table="ContentOutputTheme" output="no" hint="ORM logic for the new ContentOutputTheme table. This is a link table" {

	property name="ContentOutputThemeId" fieldtype="id" generator="native" setter="false";
	// There can be many templates and zones
	property name="ContentOutputRef" ormtype="int" fieldtype="many-to-one" cfc="ContentOutput" fkcolumn="ContentOutputRef" cascade="all";
	property name="ThemeRef" ormtype="int" fieldtype="many-to-one" cfc="Theme" fkcolumn="ThemeRef" cascade="all";
	property name="LightTheme" ormtype="yes_no" default="no";
	property name="DarkTheme" ormtype="yes_no" default="no";
	property name="Date" ormtype="timestamp";
}
