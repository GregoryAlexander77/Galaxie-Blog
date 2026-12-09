component displayName="Theme" persistent="true" table="Theme" output="no" hint="ORM logic for the new Theme table" {

	property name="ThemeId" fieldtype="id" generator="native" setter="false";
	// There are many themes for a blog
	property name="BlogRef" ormtype="int" fieldtype="many-to-one" cfc="Blog" fkcolumn="BlogRef" cascade="all";
	// There are many themes to one kendo theme
	property name="KendoThemeRef" ormtype="int" fieldtype="many-to-one" cfc="KendoTheme" fkcolumn="KendoThemeRef";
	// There is one setting per theme
	property name="ThemeSettingRef" ormtype="int" fieldtype="one-to-one" cfc="ThemeSetting" fkcolumn="ThemeSettingRef" cascade="all";
	property name="ThemeAlias" ormtype="string" length="50" default="";
	property name="ThemeName" ormtype="string" length="100" default="";
	property name="ThemeGenre" ormtype="string" length="125" default="";
	property name="SelectedTheme" ormtype="boolean" default="true" hint="This will be set to true if this is the theme that you want to be displayed at all times. The user can also choose other themes for a single post however.";
	property name="UseTheme" ormtype="boolean" default="true" hint="What themes do you want available for the blog? If the SelectedTheme is not selected, multiple themes will be displayed that rotate.";
	property name="DarkTheme" ormtype="boolean" default="false";
	property name="Date" ormtype="timestamp";
}
