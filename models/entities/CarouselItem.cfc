component displayName="CarouselItem" persistent="true" table="CarouselItem" output="no" hint="ORM logic for the new CarouselItem table. This table will have multiple records for each Carousel record." {

	property name="CarouselItemId" fieldtype="id" generator="native" setter="false";
	property name="CarouselRef" ormtype="int" fieldtype="many-to-one" cfc="Carousel" fkcolumn="CarouselRef" cascade="all" missingrowignored="true" hint="Foreign Key to the Carousel.CarouselId";
	property name="MediaRef" ormtype="int" fieldtype="many-to-one" cfc="Media" fkcolumn="MediaRef" cascade="all" missingrowignored="true" hint="Foreign Key to the Media.MediaId";
	property name="CarouselItemTitle" ormtype="string" default="" length="255" hint="Specify the title that will be shown on the carousel item";
	// Many fonts per carousel title
	property name="CarouselItemTitleFontRef" ormtype="int" fieldtype="many-to-one" cfc="Font" fkcolumn="FontRef" missingRowIgnored="true" hint="Determines the font. This is optional";
	property name="CarouselItemTitleFontColor" ormtype="string" default="" length="255" hint="The font color for this carousel title";
	property name="CarouselItemTitleFontSize" ormtype="string" default="" length="255" hint="The font color for this carousel title";
	property name="CarouselItemBody" ormtype="string" default="" length="1200" hint="Specify the body that will be shown on the carousel item";
	property name="CarouselItemBodyFontColor" ormtype="string" default="" length="255" hint="The font color for this carousel body";
	property name="CarouselItemBodyFontSize" ormtype="string" default="" length="255" hint="The font color for this carousel body";
	property name="CarouselItemUrl" ormtype="string" default="" length="255" hint="Specify the URL where the image links to when clicked.";
	property name="Date" ormtype="timestamp";
}
