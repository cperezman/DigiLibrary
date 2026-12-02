// All library queries.
public inherited sharing class LibrarySelector {
  public List<Library_Book__c> searchBooks(String searchText) {
    List<List<SObject>> results = [
      FIND :searchText
      IN ALL FIELDS
      RETURNING
        Library_Book__c(
          Id,
          Title__c,
          Author__c,
          Available_Copies__c,
          Total_Copies__c
          ORDER BY Title__c
          LIMIT 50
        )
      WITH USER_MODE
    ];
    return (List<Library_Book__c>) results[0];
  }

  // FOR UPDATE stops two people from taking the last copy at the same time.
  public Map<Id, Library_Book__c> lockBooks(Set<Id> bookIds) {
    return new Map<Id, Library_Book__c>(
      [
        SELECT Id, Available_Copies__c
        FROM Library_Book__c
        WHERE Id IN :bookIds
        WITH SYSTEM_MODE
        FOR UPDATE
      ]
    );
  }

  public List<Library_Book_Loan__c> getOpenLoans(Id borrowerId) {
    return [
      SELECT
        Id,
        Status__c,
        Loan_Start_Date__c,
        Loan_End_Date__c,
        Book__r.Title__c,
        Book__r.Author__c
      FROM Library_Book_Loan__c
      WHERE
        Borrower__c = :borrowerId
        AND Status__c != :LibraryConstants.STATUS_RETURNED
      WITH USER_MODE
      ORDER BY Loan_Start_Date__c DESC
      LIMIT 200
    ];
  }
}
