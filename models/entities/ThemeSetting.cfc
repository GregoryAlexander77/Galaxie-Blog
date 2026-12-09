component displayName="ThemeSetting" persistent="true" table="ThemeSetting" output="no" hint="ORM logic for the new ThemeSetting table" {

	property name="ThemeSettingId" fieldtype="id" generator="native" setter="false";
	// Many fonts per theme
	property name="FontRef" ormtype="int" fieldtype="many-to-one" cfc="Font" fkcolumn="FontRef" missingRowIgnored="true";
	property name="FontSize" ormtype="int" default="14";
	property name="FontSizeMobile" ormtype="int" default="12";
	property name="Breakpoint" ormtype="string" default="" length="5";
	property name="ContentWidth" ormtype="string" default="" length="15";
	property name="MainContainerWidth" ormtype="string" default="" length="15";
	property name="SideBarContainerWidth" ormtype="string" default="" length="15";
	property name="SiteOpacity" ormtype="string" default="99" length="10";
	// Header HTML
	property name="CustomHeaderHtml" ormtype="string" length="5000" default="";
	property name="CustomHeaderHtmlApplyAcrossThemes" ormtype="boolean" default="false";
	// FavIcons
	property name="FavIconHtml" ormtype="string" length="2000" default="";
	property name="FavIconHtmlApplyAcrossThemes" ormtype="boolean" default="false";
	// Are webp image formats included?
	property name="WebPImagesIncluded" ormtype="boolean" default="false" hint="For the default blog we need to include both jpg/png/gif images as well as webp as we are not sure if the user that has downloaded the blog has webp support enabled on the server. This will allow users to download this package and see the default images from the blog regardless whether their server supports webp formats or not. If this is checked, all of the core images will be replaced with webp formats if the server supports them. If the end users server supports the webp format, any new themes that are created can be set to the webp image format when the images are uploaded.";
	// Backgrounds
	property name="IncludeBackgroundImages" ormtype="boolean" default="true";
	property name="BlogBackgroundImage" ormtype="string" default="" length="255";
	property name="BlogBackgroundImageMobile" ormtype="string" default="" length="255";
	property name="BlogBackgroundImageRepeat" ormtype="string" default="" length="50";
	property name="BlogBackgroundImagePosition" ormtype="string" default="" length="50";
	property name="BlogBackgroundColor" ormtype="string" default="" length="25";
	property name="HeaderBackgroundColor" ormtype="string" default="" length="25";
	property name="HeaderBackgroundImage" ormtype="string" default="" length="255";
	property name="HeaderBodyDividerImage" ormtype="string" default="" length="255";
	property name="StretchHeaderAcrossPage" ormtype="boolean" default="false";
	property name="AlignBlogMenuWithBlogContent" ormtype="boolean" default="true";
	property name="TopMenuAlign" ormtype="string" default="" length="15";
	// I am having issues having more than one reference to the font table. I removed this relationship as it is causing errors that I don't know how to resolve other than to perform another query to get to the font table when I need the blog name font stuff.
	property name="MenuFontRef" ormtype="int";
	property name="MenuBackgroundImage" ormtype="string" default="" length="255";
	property name="CoverKendoMenuWithMenuBackgroundImage" ormtype="boolean" default="true";
	// Logos
	property name="LogoImageMobile" ormtype="string" default="" length="255";
	property name="LogoMobileWidth" ormtype="string" default="" length="255";
	property name="LogoImage" ormtype="string" default="" length="255";
	property name="LogoPaddingTop" ormtype="string" default="" length="5";
	property name="LogoPaddingRight" ormtype="string" default="" length="5";
	property name="LogoPaddingLeft" ormtype="string" default="" length="5";
	property name="LogoPaddingBottom" ormtype="string" default="" length="5";
	property name="DefaultLogoImageForSocialMediaShare" ormtype="string" default="" length="255";
	property name="BlogNameFontRef" ormtype="int";
	property name="BlogNameTextColor" ormtype="string" default="" length="20";
	property name="BlogNameFontSize" ormtype="int" default="28";
	property name="BlogNameFontSizeMobile" ormtype="int" default="20";
	property name="DisplayBlogName" ormtype="boolean" default="true";
	// Footer
	property name="FooterImage" ormtype="string" default="" length="255";
	// Tail end scripts
	property name="TailEndScripts" ormtype="string" length="5000" default="";
	property name="TailEndScriptsApplyAcrossThemes" ormtype="boolean" default="false";
	property name="Date" ormtype="timestamp";
}
