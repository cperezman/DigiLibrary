// All logic is in LibraryBookTriggerHandler.
trigger LibraryBookTrigger on Library_Book_Loan__c(
  before insert,
  before update,
  before delete,
  after insert,
  after update,
  after delete,
  after undelete
) {
  new LibraryBookTriggerHandler().run();
}
