// Connects the librarySearch component to LibraryService.
public with sharing class LibraryController {
  @AuraEnabled
  public static List<Library_Book__c> searchBooks(String searchTerm) {
    return new LibraryService().searchBooks(searchTerm);
  }

  @AuraEnabled
  public static void loanBook(Id bookId, Id borrowerId) {
    try {
      new LibraryService().loanBook(bookId, borrowerId);
    } catch (DmlException e) {
      throw createError(e.getDmlMessage(0));
    } catch (NoAvailableCopiesException e) {
      throw createError(e.getMessage());
    } catch (IllegalArgumentException e) {
      throw createError(e.getMessage());
    }
  }

  @AuraEnabled
  public static List<Library_Book_Loan__c> getOpenLoans(Id borrowerId) {
    return new LibraryService().getOpenLoans(borrowerId);
  }

  @AuraEnabled
  public static void returnBook(Id loanId) {
    try {
      new LibraryService().returnBook(loanId);
    } catch (DmlException e) {
      throw createError(e.getDmlMessage(0));
    } catch (IllegalArgumentException e) {
      throw createError(e.getMessage());
    }
  }

  private static AuraHandledException createError(String message) {
    AuraHandledException error = new AuraHandledException(message);
    error.setMessage(message); // Makes the message readable in Apex tests.
    return error;
  }
}
