import os
from flask import Flask

app = Flask(__name__)

@app.route('/')
def hello():
    # Pobranie numeru studenta ze zmiennej środowiskowej (domyślnie: Brak)
    student_id = os.environ.get('STUDENT_ID', 'Nieznany Numer')
    return f"""
        <h1>Witaj w Kontenerze Docker!</h1>
        <p>Aplikacja działa na porcie 5000.</p>
        <p>Numer studenta: <strong>{student_id}</strong></p>
    """

if __name__ == '__main__':
    app.run(debug=True, host='0.0.0.0', port=5000)