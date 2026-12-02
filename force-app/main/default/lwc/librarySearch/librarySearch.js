import { LightningElement } from "lwc";
import LightningConfirm from "lightning/confirm";
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import searchBooks from "@salesforce/apex/LibraryController.searchBooks";
import loanBook from "@salesforce/apex/LibraryController.loanBook";
import getOpenLoans from "@salesforce/apex/LibraryController.getOpenLoans";
import returnBook from "@salesforce/apex/LibraryController.returnBook";

const COLUMNS = [
  { label: "Title", fieldName: "Title__c", hideDefaultActions: true },
  { label: "Author", fieldName: "Author__c", hideDefaultActions: true },
  {
    label: "Availability",
    fieldName: "availability",
    hideDefaultActions: true,
    cellAttributes: { class: { fieldName: "availabilityClass" } }
  },
  {
    type: "button",
    initialWidth: 140,
    typeAttributes: { label: "View Details", name: "view", variant: "base" }
  }
];

const LOAN_COLUMNS = [
  { label: "Title", fieldName: "title", hideDefaultActions: true },
  { label: "Author", fieldName: "author", hideDefaultActions: true },
  {
    label: "Loan Start Date",
    fieldName: "startDate",
    type: "date-local",
    hideDefaultActions: true
  },
  { label: "Status", fieldName: "status", hideDefaultActions: true },
  {
    type: "button",
    initialWidth: 140,
    typeAttributes: { label: "Return", name: "return", variant: "base" }
  }
];

export default class LibrarySearch extends LightningElement {
  columns = COLUMNS;
  loanColumns = LOAN_COLUMNS;
  searchTerm = "";
  lastSearch = "";
  books;
  selectedBook;
  borrowerId;
  returnBorrowerId;
  loans;
  isLoading = false;

  get hasBooks() {
    return this.books?.length > 0;
  }

  get showSearchHint() {
    return !this.books;
  }

  get showNoResults() {
    return this.books?.length === 0;
  }

  get hasLoans() {
    return this.loans?.length > 0;
  }

  get showNoLoans() {
    return this.loans?.length === 0;
  }

  handleSearchTermChange(event) {
    this.searchTerm = event.detail.value;
  }

  handleKeyUp(event) {
    if (event.key === "Enter" && !this.isLoading) {
      this.handleSearch();
    }
  }

  async handleSearch() {
    this.lastSearch = this.searchTerm;
    this.selectedBook = undefined;
    this.borrowerId = undefined;
    await this.loadBooks();
  }

  handleViewBook(event) {
    this.selectedBook = event.detail.row;
  }

  handleBorrowerChange(event) {
    this.borrowerId = event.detail.recordId;
  }

  async handleRequestLoan() {
    if (!this.borrowerId) {
      this.showToast("Borrower needed", "Choose a borrower first.", "warning");
      return;
    }
    const title = this.selectedBook.Title__c;
    this.isLoading = true;
    try {
      await loanBook({
        bookId: this.selectedBook.Id,
        borrowerId: this.borrowerId
      });
      this.showToast("Success", `"${title}" was loaned.`, "success");
      this.borrowerId = undefined;
      this.refs.borrowerPicker?.clearSelection();
    } catch (error) {
      this.showError(error);
    }
    // Show the current number of copies, whether or not the loan succeeded.
    await this.loadBooks();
    await this.loadLoans();
  }

  async handleReturnBorrowerChange(event) {
    this.returnBorrowerId = event.detail.recordId;
    this.loans = undefined;
    await this.loadLoans();
  }

  async handleReturnBook(event) {
    const { id, title } = event.detail.row;
    const confirmed = await LightningConfirm.open({
      label: "Return book",
      message: `Return "${title}"?`
    });
    if (!confirmed) {
      return;
    }
    this.isLoading = true;
    try {
      await returnBook({ loanId: id });
      this.showToast("Success", `"${title}" was returned.`, "success");
    } catch (error) {
      this.showError(error);
    }
    await this.loadLoans();
    if (this.books) {
      await this.loadBooks();
    }
  }

  async loadLoans() {
    if (!this.returnBorrowerId) {
      this.isLoading = false;
      return;
    }
    this.isLoading = true;
    try {
      const loans = await getOpenLoans({ borrowerId: this.returnBorrowerId });
      this.loans = loans.map((loan) => ({
        id: loan.Id,
        title: loan.Book__r?.Title__c,
        author: loan.Book__r?.Author__c,
        startDate: loan.Loan_Start_Date__c,
        status: loan.Status__c
      }));
    } catch (error) {
      this.showError(error);
    } finally {
      this.isLoading = false;
    }
  }

  async loadBooks() {
    this.isLoading = true;
    try {
      const books = await searchBooks({ searchTerm: this.lastSearch });
      this.books = books.map((book) => this.addAvailability(book));
      if (this.selectedBook) {
        this.selectedBook = this.books.find(
          (book) => book.Id === this.selectedBook.Id
        );
      }
    } catch (error) {
      this.showError(error);
    } finally {
      this.isLoading = false;
    }
  }

  // Adds the availability text and colors shown in the table and the panel.
  addAvailability(book) {
    const isAvailable = book.Available_Copies__c > 0;
    return {
      ...book,
      availability: isAvailable
        ? `${book.Available_Copies__c} of ${book.Total_Copies__c} available`
        : "No copies available",
      availabilityClass: isAvailable
        ? "slds-text-color_success"
        : "slds-text-color_error",
      badgeClass: isAvailable ? "slds-theme_success" : "slds-theme_error"
    };
  }

  showError(error) {
    const message = error?.body?.message ?? "Something went wrong.";
    this.showToast("Error", message, "error");
  }

  showToast(title, message, variant) {
    this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
  }
}
