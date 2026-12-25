@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'SRNO - Material value help'
define view entity ZI_SRN_MATERIAL_VH
  as select distinct from ZI_SRN_INSP_RAW      as raw
    left outer join       I_ProductDescription as txt on  txt.Product  = raw.Material
                                                       and txt.Language = $session.system_language
{
  key raw.Material,
      txt.ProductDescription                     as MaterialName,
      raw.ProductGroup,

      // Category filter of the report: Solid Core = H139 / H150, Hollow = H141 / H152
      case raw.ProductGroup
        when 'H139' then cast( 'SOLID'  as abap.char(10) )
        when 'H150' then cast( 'SOLID'  as abap.char(10) )
        when 'H141' then cast( 'HOLLOW' as abap.char(10) )
        when 'H152' then cast( 'HOLLOW' as abap.char(10) )
        else             cast( ''       as abap.char(10) )
      end                                        as Category
}
