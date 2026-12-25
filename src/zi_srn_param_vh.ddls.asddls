@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Value Help - Testing Parameter'
@ObjectModel.resultSet.sizeCategory: #XS
define view entity ZI_SRN_PARAM_VH
  as select distinct from ZI_SRN_INSP_RAW
{
  @EndUserText.label: 'Testing Parameters'
  key InspParameter
}
where InspParameter is not initial
