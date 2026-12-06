-- MySQL のコンテナを初めて起動したときに一度だけ実行される。
-- アプリ用のユーザーが、開発用とテスト用（recipewallet_ で始まる）のデータベースを作ったり消したりできるようにする。
GRANT ALL PRIVILEGES ON `recipewallet\_%`.* TO 'recipewallet'@'%';
FLUSH PRIVILEGES;
