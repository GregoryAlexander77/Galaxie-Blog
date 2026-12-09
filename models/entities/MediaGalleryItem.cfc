component displayName="MediaGalleryItem" persistent="true" table="MediaGalleryItem" output="no" hint="ORM logic for the new MediaGalleryItem table. This table will have multiple records for each MediaGallery record. Each record will be an individual fancy box thing." {

	property name="MediaGalleryItemId" fieldtype="id" generator="native" setter="false";
	property name="MediaGalleryRef" ormtype="int" fieldtype="many-to-one" cfc="MediaGallery" fkcolumn="MediaGalleryRef" cascade="all" missingrowignored="true" hint="Foreign Key to the MediaGallery.MediaGalleryId";
	property name="MediaRef" ormtype="int" fieldtype="many-to-one" cfc="Media" fkcolumn="MediaRef" cascade="all" missingrowignored="true" hint="Foreign Key to the Media.MediaId";
	property name="MediaGalleryItemTitle" ormtype="string" default="" length="255" hint="Specify the title that will be shown when the image is loaded";
	property name="MediaGalleryItemUrl" ormtype="string" default="" length="255" hint="Specify the URL where the image links to when clicked.";
	property name="Date" ormtype="timestamp";
}
