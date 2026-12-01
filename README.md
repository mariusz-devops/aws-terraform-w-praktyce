# AWS i Terraform w praktyce
### Od konfiguracji w konsoli do automatyzacji chmury z IaC

Repozytorium zawiera kompletny kod źródłowy do książki **„AWS i Terraform w praktyce”** (autor: Mariusz Dworniczak). Struktura folderów odpowiada bezpośrednio pojedynczym listingom zamieszczonym w podręczniku.

---

## 📂 Spis listingów

### Rozdział 2: Konfiguracja AWS CLI jako fundamentu pod lokalnego Terraforma
* **`Listing2.1/`** – Konfiguracja dostawcy AWS (`providers.tf`) z użyciem nazwanego profilu `terraform`.
* **`Listing2.2/`** – Test połączenia z chmurą AWS (`main.tf` – tworzenie testowego bucketu S3).

### Rozdział 3: Laboratoria praktyczne (Konsola AWS vs Terraform)
* **`Listing3.1/`** – **LAB 01:** Bezpieczna, 3-warstwowa sieć VPC, brama IGW, tabele trasowania, grupy bezpieczeństwa oraz instancje EC2 (`main.tf`).
* **`Listing3.2/`** – **LAB 02:** Skalowanie instancji EC2 z wykorzystaniem Launch Template oraz Auto Scaling Group (`main.tf`).
* **`Listing3.3/`** – **LAB 03:** Wysoka dostępność (Multi-AZ) i równoważenie ruchu z Application Load Balancer (`main.tf`).
* **`Listing3.4/`** – **LAB 04:** Kod funkcji AWS Lambda w języku Python (`lambda_function.py`).
* **`Listing3.5/`** – **LAB 04:** Architektura sterowana zdarzeniami – kolejka Amazon SQS, rola IAM oraz wyzwalacz dla funkcji Lambda (`main.tf`).
* **`Listing3.6/`** – **LAB 05:** Relacyjne bazy danych w prywatnych podsieciach – Amazon RDS PostgreSQL (`main.tf`).
* **`Listing3.7/`** – **LAB 06:** Zarządzanie hasłami i konfiguracją – AWS Secrets Manager oraz SSM Parameter Store (`main.tf`).
* **`Listing3.8/`** – **LAB 07:** Przechowywanie obiektowe w Amazon S3 – Block Public Access, szyfrowanie, wersjonowanie i reguły Lifecycle (`main.tf`).
* **`Listing3.9/`** – **LAB 08:** Hosting statycznej strony WWW na S3 z siecią CDN Amazon CloudFront oraz Origin Access Control (`main.tf`).
* **`Listing3.10/`** – **LAB 09:** Konteneryzacja w chmurze – prywatny rejestr Amazon ECR oraz klaster Amazon ECS Fargate (`main.tf`).
* **`Listing3.11/`** & **`Listing3.12/`** – **LAB 10:** Pełny system Serverless – Amazon API Gateway (HTTP API), AWS Lambda oraz baza NoSQL Amazon DynamoDB (`main.tf`).

---

## 🚀 Jak pracować z listingami (krok po kroku)?

Katalogi `Listing3.1` – `Listing3.10` zawierają wyłącznie pliki konfiguracyjne konkretnych laboratoriów (`main.tf` oraz `lambda_function.py`). Aby uruchomić wybrane laboratorium zgodnie z instrukcją w książce:

1. **Sklonuj repozytorium na swój komputer:**
   ```bash
   git clone [https://github.com/mariusz-devops/aws-terraform-w-praktyce.git](https://github.com/mariusz-devops/aws-terraform-w-praktyce.git)
   cd aws-terraform-w-praktyce
   ```

2. **Utwórz własny folder roboczy dla wybranego laboratorium** (np. `AWSLAB01` dla LAB 01):
   ```bash
   mkdir AWSLAB01
   ```

3. **Skopiuj plik dostawcy oraz kod laboratorium** (dla laboratoriów od `LAB 01` do `LAB 09` wymagany jest plik `providers.tf` z `Listing2.1`):
   ```bash
   cp Listing2.1/providers.tf AWSLAB01/
   cp Listing3.1/main.tf AWSLAB01/
   ```
   *(Uwaga: w **LAB 10** blok `provider` znajduje się już bezpośrednio wewnątrz głównego pliku `main.tf`, więc kopiowanie `providers.tf` nie jest potrzebne).*

4. **Przejdź do folderu roboczego, zainicjuj Terraforma i wdróż infrastrukturę:**
   ```bash
   cd AWSLAB01
   terraform init
   terraform plan
   terraform apply -auto-approve
   ```

5. **Po zakończeniu ćwiczenia usuń zasoby**, aby uniknąć naliczania opłat na koncie AWS:
   ```bash
   terraform destroy -auto-approve
   ```

---

## 👤 Kontakt z autorem

* **Strona domowa i blog:** [www.mariusz.dworniczak.pl](https://www.mariusz.dworniczak.pl)
* **GitHub:** [@mariusz-devops](https://github.com/mariusz-devops)