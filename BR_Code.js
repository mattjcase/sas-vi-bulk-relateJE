const submitBtn = document.getElementById('linkSub');
const checkboxes = document.querySelectorAll('.form-checkbox');

// Function to update the button's disabled state
function toggleSubmitButton() {
  // Check if at least one checkbox is checked
  const anyChecked = Array.from(checkboxes).some(checkbox => checkbox.checked);
  
  // If none are checked (anyChecked is false), disabled becomes true
  submitBtn.disabled = !anyChecked;
}

// Attach the listener to every checkbox
checkboxes.forEach(checkbox => {
  checkbox.addEventListener('change', toggleSubmitButton);
});